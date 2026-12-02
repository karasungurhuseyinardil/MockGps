using System.Net;
using System.Text.RegularExpressions;
using QRCoder;

namespace MockGps.API.Infrastructure;

/// <summary>
/// Landing pages for links in Supabase auth emails. Supabase verifies the link and redirects here with a
/// one-time code; a button hands the code to the app (mockgps://auth-callback), which finishes the flow.
/// <list type="bullet">
/// <item><see cref="Path"/> — sign-up confirmation. The address is already confirmed when this page loads,
/// so it works from any device; elsewhere it says to sign in on the phone.</item>
/// <item><see cref="ResetPath"/> — password reset. PKCE ties the reset to the app that requested it, so it can
/// only be finished on that phone; on other devices the page says to open the email there.</item>
/// </list>
/// No script; the only inline content is the stylesheet.
/// </summary>
public static partial class AuthCallbackPage
{
    public const string Path = "/auth/callback";
    public const string ResetPath = "/auth/reset";
    private const string AppLink = "mockgps://auth-callback";

    [GeneratedRegex("^[A-Za-z0-9-]{1,128}$")]
    private static partial Regex SafeCode();

    public static IResult Render(HttpContext http) => RenderPage(http, recovery: false);

    public static IResult RenderReset(HttpContext http) => RenderPage(http, recovery: true);

    private static IResult RenderPage(HttpContext http, bool recovery)
    {
        var q = http.Request.Query;
        var tr = http.Request.Headers.AcceptLanguage.ToString().StartsWith("tr", StringComparison.OrdinalIgnoreCase);
        var failed = q.ContainsKey("error") || q.ContainsKey("error_code");
        var code = q["code"].ToString();
        var appHref = SafeCode().IsMatch(code) ? $"{AppLink}?code={code}" : AppLink;
        var isMobile = http.Request.Headers.UserAgent.ToString().Contains("Android", StringComparison.OrdinalIgnoreCase);

        var (title, body, buttonText) = recovery ? ResetText(tr, failed, isMobile) : ConfirmText(tr, failed, isMobile);
        var button = !failed && isMobile
            ? $"<a class=\"btn\" href=\"{WebUtility.HtmlEncode(appHref)}\">{buttonText}</a>"
            : string.Empty;
        // Password reset opened on a computer: a QR code with this same page lets the phone pick it up.
        // The code is useless without the PKCE verifier stored in the app that requested the reset.
        var qr = recovery && !failed && !isMobile && SafeCode().IsMatch(code)
            ? QrSvg($"{http.Request.Scheme}://{http.Request.Host}{ResetPath}?code={code}")
            : null;
        var mark = qr is not null
            ? $"<div class=\"qr\" role=\"img\" aria-label=\"{(tr ? "Telefonunla okutacağın QR kod" : "QR code to scan with your phone")}\">{qr}</div>"
            : $"<div class=\"mark\">{(failed ? "!" : recovery ? "🔑" : "✓")}</div>";

        var html = $$"""
            <!doctype html>
            <html lang="{{(tr ? "tr" : "en")}}">
            <head>
            <meta charset="utf-8">
            <meta name="viewport" content="width=device-width, initial-scale=1">
            <meta name="robots" content="noindex">
            <title>{{title}} · Mock GPS</title>
            <style>
              :root { color-scheme: light dark; }
              body { margin: 0; min-height: 100vh; display: grid; place-items: center; font-family: system-ui, sans-serif;
                     background: Canvas; color: CanvasText; }
              main { max-width: 26rem; padding: 2rem; text-align: center; }
              .mark { width: 3.5rem; height: 3.5rem; border-radius: 50%; display: grid; place-items: center; margin: 0 auto 1.25rem;
                      font-size: 1.75rem; color: #fff; background: {{(failed ? "#c2410c" : "#2563eb")}}; }
              h1 { font-size: 1.4rem; margin: 0 0 .75rem; }
              p { line-height: 1.5; opacity: .8; margin: 0 0 1.5rem; }
              .qr { width: 12rem; margin: 0 auto 1.5rem; padding: .5rem; background: #fff; border-radius: .75rem; }
              .qr svg { display: block; width: 100%; height: auto; }
              .btn { display: inline-block; padding: .8rem 1.6rem; border-radius: 999px; background: #2563eb; color: #fff;
                     text-decoration: none; font-weight: 600; }
            </style>
            </head>
            <body><main>
              {{mark}}
              <h1>{{title}}</h1>
              <p>{{body}}</p>
              {{button}}
            </main></body>
            </html>
            """;

        // The global policy is default-src 'none'; this page additionally needs its inline stylesheet.
        http.Response.Headers.ContentSecurityPolicy = "default-src 'none'; style-src 'unsafe-inline'; frame-ancestors 'none'";
        http.Response.Headers.CacheControl = "no-store";
        return Results.Content(html, "text/html; charset=utf-8");
    }

    private static (string Title, string Body, string Button) ConfirmText(bool tr, bool failed, bool isMobile) => (failed, tr) switch
    {
        (true, true) => ("Bağlantı geçersiz", "Bu onay bağlantısının süresi dolmuş ya da daha önce kullanılmış. Uygulamada giriş yapmayı dene; gerekirse onay e-postasını yeniden gönder.", ""),
        (true, false) => ("Link no longer valid", "This confirmation link has expired or was already used. Try signing in in the app; resend the confirmation email if needed.", ""),
        (false, true) => ("E-posta adresin onaylandı", isMobile ? "Hesabın hazır. Uygulamaya dönüp devam edebilirsin." : "Hesabın hazır. Telefonunda Mock GPS uygulamasını açıp e-posta ve şifrenle giriş yap.", "Uygulamayı aç"),
        (false, false) => ("Email confirmed", isMobile ? "Your account is ready. Return to the app to continue." : "Your account is ready. Open the Mock GPS app on your phone and sign in with your email and password.", "Open the app"),
    };

    private static (string Title, string Body, string Button) ResetText(bool tr, bool failed, bool isMobile) => (failed, tr) switch
    {
        (true, true) => ("Bağlantı geçersiz", "Bu şifre sıfırlama bağlantısının süresi dolmuş ya da daha önce kullanılmış. Uygulamadaki giriş ekranından yeni bir bağlantı iste.", ""),
        (true, false) => ("Link no longer valid", "This password reset link has expired or was already used. Request a new one from the sign-in screen in the app.", ""),
        (false, true) => isMobile
            ? ("Yeni şifreni belirle", "Devam etmek için uygulamayı aç; yeni şifreni orada belirleyeceksin.", "Uygulamada şifreni yenile")
            : ("Telefonunla devam et", "Şifre sıfırlama, isteği yaptığın telefondaki Mock GPS uygulamasında tamamlanır. QR kodu o telefonun kamerasıyla okut ya da bu e-postayı telefonda açıp bağlantıya dokun.", ""),
        (false, false) => isMobile
            ? ("Choose a new password", "Open the app to continue; you'll set your new password there.", "Reset password in the app")
            : ("Continue on your phone", "Password reset is completed in the Mock GPS app on the phone where you requested it. Scan the QR code with that phone's camera, or open this email on the phone and tap the link.", ""),
    };

    private static string QrSvg(string url)
    {
        using var generator = new QRCodeGenerator();
        using var data = generator.CreateQrCode(url, QRCodeGenerator.ECCLevel.M);
        return new SvgQRCode(data).GetGraphic(8, "#000000", "#ffffff", drawQuietZones: true, sizingMode: SvgQRCode.SizingMode.ViewBoxAttribute);
    }
}
