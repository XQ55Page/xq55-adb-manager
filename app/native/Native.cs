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

    // Hides the console window the launcher opened, once the program window is about to appear.
    public static void HideConsole()
    {
        try { IntPtr h = GetConsoleWindow(); if (h != IntPtr.Zero) ShowWindow(h, 0); } catch { }
    }

    // System DPI aware: sharp text at 125%, 150% and above. Windows scales the window on other monitors.
    public static int EnableDpiAwareness()
    {
        try { if (SetProcessDpiAwarenessContext(new IntPtr(-2))) return 2; } catch { }
        try { if (SetProcessDPIAware()) return 1; } catch { }
        return 0;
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
