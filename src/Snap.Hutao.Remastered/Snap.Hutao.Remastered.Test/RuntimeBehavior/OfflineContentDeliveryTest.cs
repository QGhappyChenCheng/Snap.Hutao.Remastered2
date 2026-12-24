// Licensed under the MIT license.

using Snap.Hutao.Remastered.Service.Game.ContentDelivery;
using System;
using System.IO;
using System.Security.Cryptography;

namespace Snap.Hutao.Remastered.Test.RuntimeBehavior;

[TestClass]
public sealed class OfflineContentDeliveryTest
{
    [TestMethod]
    public void OfflineRequestDoesNotDependOnInternetOrExistingFiles()
    {
        string root = UniqueDirectory();
        try
        {
            Assert.IsFalse(OfflineContentDelivery.IsRequested(root, null));
            Assert.IsTrue(OfflineContentDelivery.IsRequested(root, "1"));
            Directory.CreateDirectory(Path.Combine(root, OfflineContentDelivery.DirectoryName));
            Assert.IsTrue(OfflineContentDelivery.IsRequested(root, null));
        }
        finally { Directory.Delete(root, true); }
    }

    [TestMethod]
    public void ValidSnapshotSelectsOnlyExactGameVersionAndHelper()
    {
        string root = UniqueDirectory();
        try
        {
            string versionFile = OfflineContentDelivery.IslandFileName(new Version(6, 3, 0));
            string helper = OfflineContentDelivery.FullTrustFileName;
            string manifest = CreateFixture(root, versionFile) + CreateFixture(root, helper);
            File.WriteAllText(Path.Combine(root, OfflineContentDelivery.ManifestFileName), manifest);
            Assert.AreEqual(Path.Combine(root, versionFile), OfflineContentDelivery.RequireFile(root, versionFile));
            Assert.AreEqual(Path.Combine(root, helper), OfflineContentDelivery.RequireFile(root, helper));
            Assert.ThrowsExactly<FileNotFoundException>(() => OfflineContentDelivery.RequireFile(root, OfflineContentDelivery.IslandFileName(new Version(6, 4, 0))));
        }
        finally { Directory.Delete(root, true); }
    }

    [TestMethod]
    public void MissingTamperedOrDuplicateSnapshotFailsClosed()
    {
        string root = UniqueDirectory();
        try
        {
            string name = OfflineContentDelivery.FullTrustFileName;
            string path = Path.Combine(root, OfflineContentDelivery.ManifestFileName);
            Assert.ThrowsExactly<InvalidOperationException>(() => OfflineContentDelivery.RequireFile(root, name));
            string line = CreateFixture(root, name);
            File.WriteAllText(path, line + line);
            Assert.ThrowsExactly<InvalidDataException>(() => OfflineContentDelivery.RequireFile(root, name));
            File.WriteAllText(path, line);
            File.WriteAllText(Path.Combine(root, name), "altered fixture");
            Assert.ThrowsExactly<InvalidDataException>(() => OfflineContentDelivery.RequireFile(root, name));
            Assert.ThrowsExactly<ArgumentException>(() => OfflineContentDelivery.RequireFile(root, "../untrusted.dll"));
        }
        finally { Directory.Delete(root, true); }
    }

    private static string UniqueDirectory() => Directory.CreateTempSubdirectory("hutao-offline-test-").FullName;

    private static string CreateFixture(string root, string name)
    {
        byte[] data = [1, 2, 3, 4]; // inert test data, never executed
        File.WriteAllBytes(Path.Combine(root, name), data);
        return $"{Convert.ToHexString(SHA256.HashData(data))}  {name}\n";
    }
}
