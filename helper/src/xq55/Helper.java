package xq55;

import android.content.Context;
import android.content.Intent;
import android.content.IntentSender;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageInfo;
import android.content.pm.PackageInstaller;
import android.content.pm.PackageManager;
import android.content.pm.VersionedPackage;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.drawable.Drawable;
import android.os.Binder;
import android.os.IBinder;
import android.os.Looper;
import android.os.Parcel;
import android.os.RemoteException;

import java.io.File;
import java.io.FileDescriptor;
import java.io.FileOutputStream;
import java.io.PrintStream;
import java.lang.reflect.Method;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicInteger;

/**
 * XQ55 ADB Manager on-device helper.
 * Runs as the shell user through app_process:
 *   CLASSPATH=/data/local/tmp/xq55-helper.jar app_process /system/bin xq55.Helper <command>
 * Commands: version | list | scan | icons <sizePx> <dir> | uninstall <pkg>... | reinstall <pkg>...
 * Output: one tab separated line per result on stdout.
 */
public class Helper {

    static final String VERSION = "XQ55HELPER 2";
    static final int MATCH_UNINSTALLED = 0x00002000;
    static final int MATCH_DISABLED_COMPONENTS = 0x00000200;
    static final int MATCH_FLAGS = MATCH_UNINSTALLED | MATCH_DISABLED_COMPONENTS;
    static final int DELETE_SYSTEM_APP = 0x00000004;
    static final int DELETE_KEEP_DATA = 0x00000001;
    static final int USER_ID = 0;

    static PrintStream out;
    static Context ctx;

    public static void main(String[] args) {
        int code;
        try {
            out = new PrintStream(new FileOutputStream(FileDescriptor.out), true, "UTF-8");
            code = run(args);
        } catch (Throwable t) {
            System.err.println("ERR " + t);
            t.printStackTrace();
            code = 1;
        }
        if (out != null) out.flush();
        System.exit(code);
    }

    static int run(String[] a) throws Exception {
        if (a.length == 0) return usage();
        String c = a[0];
        if (c.equals("version")) { out.println(VERSION); return 0; }
        if (c.equals("list")) return list();
        if (c.equals("scan")) return scan();
        if (c.equals("icons") && a.length >= 3) return icons(Integer.parseInt(a[1]), a[2]);
        if (c.equals("uninstall")) {
            int fail = 0;
            for (int i = 1; i < a.length; i++) if (!uninstall(a[i])) fail++;
            return fail == 0 ? 0 : 3;
        }
        if (c.equals("reinstall")) {
            int fail = 0;
            for (int i = 1; i < a.length; i++) if (!reinstall(a[i])) fail++;
            return fail == 0 ? 0 : 3;
        }
        return usage();
    }

    static int usage() {
        System.err.println("usage: xq55.Helper version | list | scan | icons <size> <dir> | uninstall <pkg>... | reinstall <pkg>...");
        return 2;
    }

    static Context context() throws Exception {
        if (ctx != null) return ctx;
        if (Looper.getMainLooper() == null) Looper.prepareMainLooper();
        Class<?> at = Class.forName("android.app.ActivityThread");
        Object thread = at.getMethod("systemMain").invoke(null);
        ctx = (Context) at.getMethod("getSystemContext").invoke(thread);
        return ctx;
    }

    @SuppressWarnings("deprecation")
    static List<PackageInfo> packages(PackageManager pm) {
        return pm.getInstalledPackages(MATCH_FLAGS);
    }

    static String clean(String s) {
        if (s == null) return "";
        return s.replace('\t', ' ').replace('\n', ' ').replace('\r', ' ').trim();
    }

    // ---------- list ----------
    static int list() throws Exception {
        PackageManager pm = context().getPackageManager();
        List<PackageInfo> all = packages(pm);
        int n = 0;
        for (PackageInfo pi : all) {
            ApplicationInfo ai = pi.applicationInfo;
            if (ai == null) continue;
            String label;
            try { label = clean(String.valueOf(ai.loadLabel(pm))); } catch (Throwable t) { label = ""; }
            boolean sys = (ai.flags & ApplicationInfo.FLAG_SYSTEM) != 0;
            boolean inst = (ai.flags & ApplicationInfo.FLAG_INSTALLED) != 0;
            int st;
            try { st = pm.getApplicationEnabledSetting(pi.packageName); } catch (Throwable t) { st = 0; }
            boolean enabled = ai.enabled && st != 2 && st != 3 && st != 4;
            out.println("P\t" + pi.packageName + "\t" + label + "\t" + (sys ? 1 : 0) + "\t" + (inst ? 1 : 0) + "\t" + (enabled ? 1 : 0));
            n++;
        }
        out.println("END\t" + n);
        return 0;
    }

    // ---------- scan ----------
    // Facts for the suspicious apps check, one line per installed package:
    // A<TAB>pkg<TAB>label<TAB>system<TAB>updatedSystem<TAB>installer<TAB>hasLauncher<TAB>certSha1,...<TAB>grantedSensitivePerms,...<TAB>firstInstallMs
    static final String[] SENSITIVE = {
        "READ_SMS", "RECEIVE_SMS", "SEND_SMS", "RECEIVE_MMS", "READ_CALL_LOG", "PROCESS_OUTGOING_CALLS", "ANSWER_PHONE_CALLS",
        "RECORD_AUDIO", "CAMERA", "ACCESS_FINE_LOCATION", "ACCESS_BACKGROUND_LOCATION", "READ_CONTACTS",
        "READ_PHONE_NUMBERS", "BODY_SENSORS", "READ_MEDIA_IMAGES", "READ_EXTERNAL_STORAGE"
    };
    static final int GET_PERMISSIONS = 0x00001000;
    static final int GET_SIGNATURES = 0x00000040;
    static final int GET_SIGNING_CERTIFICATES = 0x08000000;

    @SuppressWarnings("deprecation")
    static int scan() throws Exception {
        PackageManager pm = context().getPackageManager();
        java.util.HashSet<String> launch = new java.util.HashSet<String>();
        try {
            Intent li = new Intent(Intent.ACTION_MAIN);
            li.addCategory(Intent.CATEGORY_LAUNCHER);
            for (android.content.pm.ResolveInfo ri : pm.queryIntentActivities(li, 0))
                if (ri.activityInfo != null) launch.add(ri.activityInfo.packageName);
        } catch (Throwable t) { }
        java.util.HashSet<String> sens = new java.util.HashSet<String>();
        for (String x : SENSITIVE) sens.add("android.permission." + x);
        List<PackageInfo> all = pm.getInstalledPackages(0);
        int n = 0;
        for (PackageInfo base : all) {
            ApplicationInfo ai = base.applicationInfo;
            if (ai == null || (ai.flags & ApplicationInfo.FLAG_INSTALLED) == 0) continue;
            String pkg = base.packageName;
            boolean sys = (ai.flags & ApplicationInfo.FLAG_SYSTEM) != 0;
            boolean upd = (ai.flags & ApplicationInfo.FLAG_UPDATED_SYSTEM_APP) != 0;
            String label;
            try { label = clean(String.valueOf(ai.loadLabel(pm))); } catch (Throwable t) { label = ""; }
            String inst = "";
            try {
                Object src = pm.getClass().getMethod("getInstallSourceInfo", String.class).invoke(pm, pkg);
                Object v = src.getClass().getMethod("getInstallingPackageName").invoke(src);
                if (v != null) inst = String.valueOf(v);
            } catch (Throwable t) {
                try { String v = pm.getInstallerPackageName(pkg); if (v != null) inst = v; } catch (Throwable t2) { }
            }
            StringBuilder perms = new StringBuilder();
            try {
                PackageInfo pi = pm.getPackageInfo(pkg, GET_PERMISSIONS);
                if (pi.requestedPermissions != null && pi.requestedPermissionsFlags != null)
                    for (int i = 0; i < pi.requestedPermissions.length; i++)
                        if ((pi.requestedPermissionsFlags[i] & PackageInfo.REQUESTED_PERMISSION_GRANTED) != 0 && sens.contains(pi.requestedPermissions[i])) {
                            if (perms.length() > 0) perms.append(',');
                            perms.append(pi.requestedPermissions[i].substring(19));
                        }
            } catch (Throwable t) { }
            StringBuilder certs = new StringBuilder();
            try {
                android.content.pm.Signature[] sigs = null;
                try {
                    PackageInfo pi = pm.getPackageInfo(pkg, GET_SIGNING_CERTIFICATES);
                    if (pi.signingInfo != null) sigs = pi.signingInfo.getApkContentsSigners();
                } catch (Throwable t) { }
                if (sigs == null) sigs = pm.getPackageInfo(pkg, GET_SIGNATURES).signatures;
                if (sigs != null) {
                    java.security.MessageDigest md = java.security.MessageDigest.getInstance("SHA-1");
                    for (android.content.pm.Signature sg : sigs) {
                        byte[] d = md.digest(sg.toByteArray());
                        if (certs.length() > 0) certs.append(',');
                        for (byte b : d) certs.append(String.format("%02X", b & 0xff));
                    }
                }
            } catch (Throwable t) { }
            out.println("A\t" + pkg + "\t" + label + "\t" + (sys ? 1 : 0) + "\t" + (upd ? 1 : 0) + "\t" + clean(inst) + "\t"
                + (launch.contains(pkg) ? 1 : 0) + "\t" + certs + "\t" + perms + "\t" + base.firstInstallTime);
            n++;
        }
        out.println("END\t" + n);
        return 0;
    }

    // ---------- icons ----------
    static int icons(final int size, String dirPath) throws Exception {
        final PackageManager pm = context().getPackageManager();
        final File dir = new File(dirPath);
        dir.mkdirs();
        File[] old = dir.listFiles();
        if (old != null) for (File f : old) f.delete();
        List<PackageInfo> all = packages(pm);
        final AtomicInteger count = new AtomicInteger();
        ExecutorService pool = Executors.newFixedThreadPool(4);
        List<Future<?>> jobs = new ArrayList<Future<?>>();
        for (final PackageInfo pi : all) {
            if (pi.applicationInfo == null) continue;
            jobs.add(pool.submit(new Runnable() {
                public void run() {
                    try {
                        Drawable d = pi.applicationInfo.loadIcon(pm);
                        if (d == null) return;
                        Bitmap b = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888);
                        Canvas cv = new Canvas(b);
                        d.setBounds(0, 0, size, size);
                        d.draw(cv);
                        FileOutputStream fo = new FileOutputStream(new File(dir, pi.packageName + ".png"));
                        b.compress(Bitmap.CompressFormat.PNG, 100, fo);
                        fo.close();
                        b.recycle();
                        count.incrementAndGet();
                    } catch (Throwable ignored) {
                    }
                }
            }));
        }
        for (Future<?> f : jobs) {
            try { f.get(30, TimeUnit.SECONDS); } catch (Throwable ignored) { }
        }
        pool.shutdownNow();
        out.println("ICONS\t" + count.get());
        return 0;
    }

    // ---------- package installer access ----------
    static Object packageInstaller() throws Exception {
        Class<?> sm = Class.forName("android.os.ServiceManager");
        IBinder b = (IBinder) sm.getMethod("getService", String.class).invoke(null, "package");
        Object ipm = Class.forName("android.content.pm.IPackageManager$Stub").getMethod("asInterface", IBinder.class).invoke(null, b);
        return ipm.getClass().getMethod("getPackageInstaller").invoke(ipm);
    }

    static Method findMethod(Object target, String name, int params) {
        for (Method m : target.getClass().getMethods()) {
            if (m.getName().equals(name) && m.getParameterTypes().length == params) return m;
        }
        return null;
    }

    static boolean isInstalled(String pkg) {
        try {
            PackageManager pm = context().getPackageManager();
            ApplicationInfo ai = pm.getApplicationInfo(pkg, MATCH_FLAGS);
            return (ai.flags & ApplicationInfo.FLAG_INSTALLED) != 0;
        } catch (Throwable t) {
            return false;
        }
    }

    // ---------- uninstall ----------
    static boolean uninstall(String pkg) {
        try {
            PackageManager pm = context().getPackageManager();
            ApplicationInfo ai;
            try {
                ai = pm.getApplicationInfo(pkg, MATCH_FLAGS);
            } catch (Throwable t) {
                out.println("FAIL\t" + pkg + "\tunknown package");
                return false;
            }
            boolean sys = (ai.flags & ApplicationInfo.FLAG_SYSTEM) != 0;
            // Same as "pm uninstall -k --user 0": keep the app data, so a restore brings the app back as it was
            int flags = DELETE_KEEP_DATA | (sys ? DELETE_SYSTEM_APP : 0);
            Object installer = packageInstaller();
            Method m = null;
            for (Method x : installer.getClass().getMethods()) {
                Class<?>[] p = x.getParameterTypes();
                if (x.getName().equals("uninstall") && p.length == 5 && p[0] == VersionedPackage.class) { m = x; break; }
            }
            if (m == null) { out.println("FAIL\t" + pkg + "\tno uninstall method"); return false; }
            LocalSender sender = new LocalSender();
            m.invoke(installer, new VersionedPackage(pkg, -1), "com.android.shell", flags, sender.intentSender(), USER_ID);
            Intent r = sender.await(30);
            int status = r == null ? 1 : r.getIntExtra(PackageInstaller.EXTRA_STATUS, 1);
            String msg = r == null ? "no result" : clean(r.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE));
            if (status == PackageInstaller.STATUS_SUCCESS) {
                out.println("OK\t" + pkg + "\t" + msg);
                return true;
            }
            out.println("FAIL\t" + pkg + "\tstatus " + status + " " + msg);
            return false;
        } catch (Throwable t) {
            Throwable c = t.getCause() != null ? t.getCause() : t;
            out.println("FAIL\t" + pkg + "\t" + clean(c.toString()));
            return false;
        }
    }

    // ---------- reinstall ----------
    static boolean reinstall(String pkg) {
        try {
            Object installer = packageInstaller();
            Method m = findMethod(installer, "installExistingPackage", 6);
            if (m == null) { out.println("FAIL\t" + pkg + "\tno installExistingPackage method"); return false; }
            LocalSender sender = new LocalSender();
            m.invoke(installer, pkg, 0x00400000, 0, sender.intentSender(), USER_ID, null);
            Intent r = sender.await(30);
            int status = r == null ? 1 : r.getIntExtra(PackageInstaller.EXTRA_STATUS, 1);
            String msg = r == null ? "no result" : clean(r.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE));
            if (status == PackageInstaller.STATUS_SUCCESS || (r == null && isInstalled(pkg))) {
                out.println("OK\t" + pkg + "\t" + msg);
                return true;
            }
            out.println("FAIL\t" + pkg + "\tstatus " + status + " " + msg);
            return false;
        } catch (Throwable t) {
            Throwable c = t.getCause() != null ? t.getCause() : t;
            out.println("FAIL\t" + pkg + "\t" + clean(c.toString()));
            return false;
        }
    }

    /**
     * A plain Binder that answers the first IIntentSender transaction (send),
     * so PackageInstaller results arrive in this process without a receiver.
     */
    static class LocalSender extends Binder {
        static final String DESCRIPTOR = "android.content.IIntentSender";
        final CountDownLatch latch = new CountDownLatch(1);
        volatile Intent result;

        @Override
        protected boolean onTransact(int code, Parcel data, Parcel reply, int flags) throws RemoteException {
            if (code != IBinder.FIRST_CALL_TRANSACTION) return super.onTransact(code, data, reply, flags);
            data.enforceInterface(DESCRIPTOR);
            data.readInt();
            if (data.readInt() != 0) result = Intent.CREATOR.createFromParcel(data);
            latch.countDown();
            return true;
        }

        IntentSender intentSender() throws Exception {
            Object target = Class.forName(DESCRIPTOR + "$Stub").getMethod("asInterface", IBinder.class).invoke(null, this);
            return (IntentSender) IntentSender.class.getConstructor(Class.forName(DESCRIPTOR)).newInstance(target);
        }

        Intent await(int seconds) throws InterruptedException {
            latch.await(seconds, TimeUnit.SECONDS);
            return result;
        }
    }
}
