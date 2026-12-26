using System.Net;

const string page = "https://github.com/Moved/Repo/releases/tag/v0.2.9.261227";
const string latest = "https://github.com/Moved/Repo/releases/latest";
const string meta = "<head><meta name=\"octolytics-dimension-repository_id\" content=\"1508607949\" /></head>";
const string release = """{"draft":false,"prerelease":false,"tag_name":"v0.2.9.261227","html_url":"https://github.com/Moved/Repo/releases/tag/v0.2.9.261227"}""";
var expected = new Version(0, 2, 9, 261227);

static HttpResponseMessage Body(string text) => new() { Content = new StringContent(text) };
static HttpResponseMessage Redirect(string url) => new(HttpStatusCode.Found)
    { Headers = { Location = new Uri(url, UriKind.RelativeOrAbsolute) } };
static HttpResponseMessage Throttled() => new(HttpStatusCode.TooManyRequests);

static async Task Check(Version? expected, params HttpResponseMessage[] replies)
{
    var handler = new Fixture(new Queue<HttpResponseMessage>(replies));
    using var client = new HttpClient(handler);
    var actual = await ReleaseFeed.ResolveAsync(client, CancellationToken.None);
    if (expected != actual || handler.Left != 0) throw new Exception($"Unexpected result {actual}, {handler.Left} unused replies");
}

await Check(expected, Body(release));
await Check(null, Body(release.Replace("github.com", "github.com.example")));
await Check(null, Body(release.Replace("false", "true")));
await Check(null, Body(release.Replace("/tag/v0.2.", "/tag/v0.3.")));
await Check(expected, Throttled(), Redirect(latest), Redirect("tag/v0.2.9.261227"), Body(meta));
await Check(expected, Throttled(), Redirect(page), Body(meta));
await Check(null, Throttled(), Redirect(page), Body(meta.Replace("1508607949","1")));
await Check(null, Throttled(), Redirect(latest), Redirect(latest));
await Check(null, Throttled(), Body("no redirect"));
await Check(null, Throttled(), new HttpResponseMessage(HttpStatusCode.MovedPermanently));
await Check(null, Throttled(), Redirect(latest), Redirect(latest.Replace("Moved", "Next1")),
    Redirect(latest.Replace("Moved", "Next2")), Redirect(latest.Replace("Moved", "Next3")), Redirect(latest.Replace("Moved", "Next4")));
foreach (var url in new[] { page.Replace("https:", "http:"), page.Replace("github.com", "github.com:8443"),
    page.Replace("github.com", "github.com.example"), page.Replace("github.com", "name@github.com"),
    page + "-rc", page + "?test", page.Replace("/tag/v0.2.9.261227", "/tag/latest") })
{
    await Check(null, Throttled(), Redirect(url));
}
Console.WriteLine("::notice::Launcher passed API, fallback, multiple renames, identity mismatch, untrusted redirects and version tests");
if (args.Contains("--live"))
{
    var current = ReleaseFeed.LatestVersion();
    Console.WriteLine($"::notice::Launcher sees {current}");
    if (current != new Version(0, 2, 9, 261226)) throw new Exception("Unexpected live version");
}

sealed class Fixture(Queue<HttpResponseMessage> replies) : HttpMessageHandler
{
    private bool first = true;
    public int Left => replies.Count;
    protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken token)
    {
        if (first && request.RequestUri?.AbsoluteUri != "https://api.github.com/repositories/1508607949/releases/latest")
            throw new Exception("Unexpected API URL");
        if (!first && request.RequestUri?.Host != "github.com") throw new Exception("Unexpected fallback host");
        first = false;
        return Task.FromResult(replies.Dequeue());
    }
}
