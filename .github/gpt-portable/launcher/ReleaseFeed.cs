// Licensed under the MIT license.
using System.Text.Json;
using System.Text.RegularExpressions;

internal static class ReleaseFeed
{
    private const string RepositoryId = "1508607949";
    private const string Api = "https://api.github.com/repositories/" + RepositoryId + "/releases/latest";
    private const string Latest = "https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/releases/latest";

    // The launcher only offers an update. The script independently resolves and
    // verifies any download. One budget covers the API and all fallback hops.
    internal static Version? LatestVersion()
    {
        using var handler = new HttpClientHandler { AllowAutoRedirect = false };
        using var client = new HttpClient(handler) { MaxResponseContentBufferSize = 1024 * 1024 };
        client.DefaultRequestHeaders.UserAgent.ParseAdd("Snap-Hutao-Portable-Launcher/1.0");
        using var timeout = new CancellationTokenSource(TimeSpan.FromMilliseconds(2500));
        return ResolveAsync(client, timeout.Token).WaitAsync(timeout.Token).GetAwaiter().GetResult();
    }

    internal static async Task<Version?> ResolveAsync(HttpClient client, CancellationToken token)
    {
        try
        {
            using var response = await client.GetAsync(Api, token);
            if (response.IsSuccessStatusCode)
            {
                using var release = JsonDocument.Parse(await response.Content.ReadAsByteArrayAsync(token));
                var root = release.RootElement;
                if (root.GetProperty("draft").GetBoolean() || root.GetProperty("prerelease").GetBoolean() ||
                    !Uri.TryCreate(root.GetProperty("html_url").GetString(), UriKind.Absolute, out Uri? page) ||
                    !TryParsePage(page, out string tag, out Version? version) ||
                    tag != root.GetProperty("tag_name").GetString())
                {
                    return null;
                }
                return version;
            }
        }
        catch (Exception ex) when (ex is HttpRequestException or JsonException or KeyNotFoundException)
        {
            // A rate-limited or unavailable API need not prevent a web check.
        }

        var next = new Uri(Latest);
        HashSet<Uri> seen = [];
        for (int hop = 0; hop < 5 && seen.Add(next); ++hop)
        {
            using var request = new HttpRequestMessage(HttpMethod.Head, next);
            using var response = await client.SendAsync(request, token);
            if ((int)response.StatusCode is not (301 or 302 or 303 or 307 or 308) ||
                response.Headers.Location is not Uri location ||
                !Uri.TryCreate(next, location, out next) ||
                !TryParsePage(next, out _, out Version? version))
            {
                return null;
            }
            if (version is not null)
            {
                // Limit the fallback to the same repository, even after a name is reused.
                using var page = await client.GetAsync(next, token);
                if (!page.IsSuccessStatusCode) return null;
                string html = await page.Content.ReadAsStringAsync(token);
                int end = html.IndexOf("</head>", StringComparison.OrdinalIgnoreCase);
                return end > 0 && Regex.IsMatch(html[..end],
                    @"<meta\s+name=""octolytics-dimension-repository_id""\s+content=""" + RepositoryId + "\"")
                    ? version : null;
            }
        }
        return null;
    }

    private static bool TryParsePage(Uri page, out string tag, out Version? version)
    {
        version = null;
        tag = "";
        if (page.Scheme != Uri.UriSchemeHttps || page.Host != "github.com" || !page.IsDefaultPort ||
            page.UserInfo.Length != 0 || page.Query.Length != 0 || page.Fragment.Length != 0)
        {
            return false;
        }
        var match = Regex.Match(page.AbsolutePath,
            @"^/[a-zA-Z0-9-]+/[a-zA-Z0-9_.-]+/releases/(?:latest|tag/([vV]?([0-9]+\.[0-9]+\.[0-9]+\.[0-9]+)))/?$");
        tag = match.Groups[1].Value;
        return match.Success && (tag.Length == 0 || Version.TryParse(match.Groups[2].Value, out version));
    }
}
