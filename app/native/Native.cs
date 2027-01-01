using System;
using System.Runtime.InteropServices;

// Integrates the window title bar with the app surface (Windows 11). Harmless on older Windows.
public static class XQ55Native
{
    [DllImport("dwmapi.dll")]
    private static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int value, int size);

    [DllImport("user32.dll")]
    private static extern bool SetProcessDpiAwarenessContext(IntPtr value);
    [DllImport("user32.dll")]
    private static extern bool SetProcessDPIAware();
    [DllImport("kernel32.dll")]
    private static extern IntPtr GetConsoleWindow();
    [DllImport("user32.dll")]
    private static extern bool ShowWindow(IntPtr hwnd, int cmd);

    [DllImport("kernel32.dll")]
    private static extern bool FreeConsole();

    [StructLayout(LayoutKind.Sequential)]
    private struct PARAFORMAT2
    {
        public int cbSize; public uint dwMask; public short wNumbering; public short wEffects;
        public int dxStartIndent; public int dxRightIndent; public int dxOffset;
        public short wAlignment; public short cTabCount;
        [MarshalAs(UnmanagedType.ByValArray, SizeConst = 32)] public int[] rgxTabs;
        public int dySpaceBefore; public int dySpaceAfter; public int dyLineSpacing;
        public short sStyle; public byte bLineSpacingRule; public byte bOutlineLevel;
        public short wShadingWeight; public short wShadingStyle; public short wNumberingStart;
        public short wNumberingStyle; public short wNumberingTab; public short wBorderSpace;
        public short wBorderWidth; public short wBorders;
    }
    [DllImport("user32.dll")]
    private static extern IntPtr SendMessage(IntPtr hWnd, int msg, IntPtr wParam, ref PARAFORMAT2 lParam);

    // Makes the selected paragraph of a rich text box right-to-left and right aligned for Arabic,
    // or left-to-right and left aligned for English, so each log line reads in its own direction.
    public static void SetParagraphDirection(IntPtr hWnd, bool rtl)
    {
        try
        {
            PARAFORMAT2 pf = new PARAFORMAT2();
            pf.cbSize = Marshal.SizeOf(typeof(PARAFORMAT2));
            pf.rgxTabs = new int[32];
            pf.dwMask = 0x00010000 | 0x00000008;          // PFM_RTLPARA | PFM_ALIGNMENT
            pf.wEffects = (short)(rtl ? 0x0001 : 0);        // PFE_RTLPARA
            pf.wAlignment = (short)(rtl ? 2 : 1);           // PFA_RIGHT : PFA_LEFT
            SendMessage(hWnd, 0x0447, IntPtr.Zero, ref pf); // EM_SETPARAFORMAT
        }
        catch { }
    }

    // Removes the console window the launcher opened. Hiding works for the classic console,
    // and detaching closes it in Windows Terminal too, where a hidden handle has no effect.
    public static void HideConsole()
    {
        try { IntPtr h = GetConsoleWindow(); if (h != IntPtr.Zero) ShowWindow(h, 0); } catch { }
        try { FreeConsole(); } catch { }
    }

    // System DPI aware: sharp text at 125%, 150% and above. Windows scales the window on other monitors.
    public static int EnableDpiAwareness()
    {
        try { if (SetProcessDpiAwarenessContext(new IntPtr(-2))) return 2; } catch { }
        try { if (SetProcessDPIAware()) return 1; } catch { }
        return 0;
    }

    // Asks Windows 11 for the rounded corners of its own menus. Windows 10 refuses, and the menu stays square.
    public static bool RoundCorners(IntPtr hwnd)
    {
        try { int corner = 2; return DwmSetWindowAttribute(hwnd, 33, ref corner, 4) == 0; } catch { return false; }
    }

    private static int ColorRef(int rgb)
    {
        int r = (rgb >> 16) & 0xFF, g = (rgb >> 8) & 0xFF, b = rgb & 0xFF;
        return r | (g << 8) | (b << 16);
    }

    public static bool StyleTitleBar(IntPtr hwnd, int captionRgb, int textRgb, int borderRgb)
    {
        try
        {
            int corner = 2;                       // DWMWCP_ROUND
            DwmSetWindowAttribute(hwnd, 33, ref corner, 4);
            int border = ColorRef(borderRgb);     // DWMWA_BORDER_COLOR
            DwmSetWindowAttribute(hwnd, 34, ref border, 4);
            int caption = ColorRef(captionRgb);   // DWMWA_CAPTION_COLOR
            int ok = DwmSetWindowAttribute(hwnd, 35, ref caption, 4);
            int text = ColorRef(textRgb);         // DWMWA_TEXT_COLOR
            DwmSetWindowAttribute(hwnd, 36, ref text, 4);
            return ok == 0;
        }
        catch { return false; }
    }
}
