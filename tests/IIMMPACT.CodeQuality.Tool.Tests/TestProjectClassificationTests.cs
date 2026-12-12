using Xunit;

namespace IIMMPACT.CodeQuality.Tool.Tests;

public class TestProjectClassificationTests
{
    [Fact]
    public void MicrosoftNetTestSdk_ClassifiesAsStandaloneTestProject()
    {
        Assert.True(ScanCollector.IsStandaloneTestProject(
            isTestProject: "",
            isTestingPlatformApplication: "",
            usingWebSdk: "",
            packageReferences: ["Microsoft.NET.Test.Sdk", "xunit"]));
    }

    [Fact]
    public void ExplicitIsTestProject_ClassifiesAsStandaloneTestProject()
    {
        Assert.True(ScanCollector.IsStandaloneTestProject(
            isTestProject: "true",
            isTestingPlatformApplication: "",
            usingWebSdk: "",
            packageReferences: []));
    }

    [Fact]
    public void WebSdkProject_IsNeverSkippedEvenWithTestMarkers()
    {
        Assert.False(ScanCollector.IsStandaloneTestProject(
            isTestProject: "true",
            isTestingPlatformApplication: "true",
            usingWebSdk: "true",
            packageReferences: ["Microsoft.NET.Test.Sdk"]));
    }

    [Fact]
    public void TestingPlatformApplication_ClassifiesAsStandaloneTestProject()
    {
        Assert.True(ScanCollector.IsStandaloneTestProject(
            isTestProject: "",
            isTestingPlatformApplication: "true",
            usingWebSdk: "",
            packageReferences: ["xunit.v3"]));
    }

    [Fact]
    public void NormalLibraryOrConsoleApp_IsNotTestProject()
    {
        Assert.False(ScanCollector.IsStandaloneTestProject(
            isTestProject: "",
            isTestingPlatformApplication: "",
            usingWebSdk: "",
            packageReferences: ["IIMMPACT.CodeQuality"]));
    }
}
