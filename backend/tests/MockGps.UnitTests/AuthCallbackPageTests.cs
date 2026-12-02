using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.DependencyInjection;
using MockGps.API.Infrastructure;
using Shouldly;
using Xunit;

namespace MockGps.UnitTests;

public class AuthCallbackPageTests
{
    private const string Android = "Mozilla/5.0 (Linux; Android 12; SM-G975F) AppleWebKit/537.36 Chrome/131 Mobile Safari/537.36";
    private const string Desktop = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/131 Safari/537.36";

    private static async Task<string> Render(Func<HttpContext, IResult> page, string userAgent, string query, string lang = "tr-TR")
    {
        var http = new DefaultHttpContext { RequestServices = new ServiceCollection().AddLogging().BuildServiceProvider() };
        http.Request.QueryString = new QueryString(query);
        http.Request.Headers.UserAgent = userAgent;
        http.Request.Headers.AcceptLanguage = lang;
        var body = new MemoryStream();
        http.Response.Body = body;
        await page(http).ExecuteAsync(http);
        return System.Text.Encoding.UTF8.GetString(body.ToArray());
    }

    [Fact]
    public async Task Reset_on_phone_hands_the_code_to_the_app()
    {
        var html = await Render(AuthCallbackPage.RenderReset, Android, "?code=abc-123");
        html.ShouldContain("href=\"mockgps://auth-callback?code=abc-123\"");
        html.ShouldContain("Uygulamada şifreni yenile");
    }

    [Fact]
    public async Task Reset_on_desktop_says_to_open_the_email_on_the_phone_without_an_app_link()
    {
        var html = await Render(AuthCallbackPage.RenderReset, Desktop, "?code=abc-123", "en-US");
        html.ShouldContain("Continue on your phone");
        html.ShouldNotContain("mockgps://");
        html.ShouldContain("<svg");
        html.ShouldNotContain("<?xml");
    }

    [Fact]
    public async Task Reset_without_a_valid_code_shows_no_qr()
    {
        var html = await Render(AuthCallbackPage.RenderReset, Desktop, "?code=%22%3E%3Cscript%3E");
        html.ShouldNotContain("<svg");
        html.ShouldNotContain("<script>");
    }

    [Fact]
    public async Task Expired_reset_link_explains_how_to_request_a_new_one()
    {
        var html = await Render(AuthCallbackPage.RenderReset, Android, "?error=access_denied&error_code=otp_expired");
        html.ShouldContain("Bağlantı geçersiz");
        html.ShouldContain("yeni bir bağlantı iste");
        html.ShouldNotContain("class=\"btn\"");
    }

    [Fact]
    public async Task Unsafe_code_is_not_put_into_the_app_link()
    {
        var html = await Render(AuthCallbackPage.Render, Android, "?code=%22%3E%3Cscript%3E");
        html.ShouldContain("href=\"mockgps://auth-callback\"");
        html.ShouldNotContain("<script>");
    }
}
