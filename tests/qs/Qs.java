import android.content.Context; import android.content.om.*; import android.os.*; import android.util.TypedValue;
import java.lang.reflect.*;
/** تجربة: هل يستطيع مستخدم shell تقصير قائمة مربعات الإعدادات السريعة بطبقة فوق نص النظام */
public class Qs {
  public static void main(String[] a) throws Exception {
    Class<?> fo = Class.forName("android.content.om.FabricatedOverlay"), fb = Class.forName("android.content.om.FabricatedOverlay$Builder");
    Object o;
    Constructor<?> c3 = null; for (Constructor<?> c : fb.getDeclaredConstructors()) { System.out.println("ctor " + c); if (c.getParameterTypes().length == 3) c3 = c; }
    c3.setAccessible(true); Object b = c3.newInstance("com.android.shell", "xq55qs", "com.android.systemui");
    if (a.length > 1 && !a[1].isEmpty()) fb.getMethod("setTargetOverlayable", String.class).invoke(b, a[1]);
    Method set = null; for (Method m : fb.getMethods()) { Class<?>[] p = m.getParameterTypes(); if (m.getName().equals("setResourceValue") && p.length >= 3 && p[2] == String.class) set = m; }
    System.out.println("set " + set);
    if (set.getParameterTypes().length == 4) set.invoke(b, "com.android.systemui:string/quick_settings_tiles_stock", TypedValue.TYPE_STRING, a[0], null);
    else set.invoke(b, "com.android.systemui:string/quick_settings_tiles_stock", TypedValue.TYPE_STRING, a[0]);
    o = fb.getMethod("build").invoke(b);
    Class<?> tb = Class.forName("android.content.om.OverlayManagerTransaction$Builder"); Constructor<?> tc = tb.getDeclaredConstructor(); tc.setAccessible(true); Object t = tc.newInstance();
    tb.getMethod("registerFabricatedOverlay", fo).invoke(t, o);
    Object id = fo.getMethod("getIdentifier").invoke(o);
    for (Method m : tb.getMethods()) if (m.getName().equals("setEnabled") && m.getParameterTypes().length == 3) m.invoke(t, id, true, 0);
    Object tx = tb.getMethod("build").invoke(t);
    IBinder ib = (IBinder) Class.forName("android.os.ServiceManager").getMethod("getService", String.class).invoke(null, "overlay");
    Object om = Class.forName("android.content.om.IOverlayManager$Stub").getMethod("asInterface", IBinder.class).invoke(null, ib);
    try { om.getClass().getMethod("commit", Class.forName("android.content.om.OverlayManagerTransaction")).invoke(om, tx); System.out.println("COMMIT OK"); }
    catch (InvocationTargetException e) { System.out.println("COMMIT FAILED " + e.getCause()); }
  }
}
