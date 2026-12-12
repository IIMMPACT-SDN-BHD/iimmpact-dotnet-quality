#!/usr/bin/env bash
# End-to-end proof of the strict quality gate.
#
# The tool now verifies a per-declaration baseline against a complete scan. This
# script packs the package + tool, builds a violating consumer, then exercises:
#   1. check fails when no trusted baseline exists
#   2. bootstrap proposes a baseline from a verified source revision
#   3. check passes when every violation is inside its allowance
#   4. growth inside an allowance's declaration still fails (frozen scope)
#   5. a new declaration's violation fails even at the same metric
#   6. a forged/raised baseline is rejected
#   7. a missing-TFM compilation fails even though the build passes
#   8. a malformed SARIF log fails
#   9. uppercase NONE in .editorconfig fails
#  10. NoWarn in the project file fails
#  11. an analyzer-disabled build fails
#  12. a fake generated exclusion fails
#  13. an empty clean scan passes with real execution evidence
#  14. a single-target framework change maps the trusted allowances; growth after it fails
#
# The consumer lives in a disposable git repository under agent-tmp so `check`
# can read baselines from an approved commit, never from the working tree.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# Keep each run's feed, caches and build outputs separate.
WORK="$(mktemp -d "${TMPDIR:-/tmp}/iimmpact-dotnet-quality-fixture.XXXXXX")"
FEED="$WORK/feed"
CONSUMER="$WORK/consumer"
SLN="$CONSUMER/Fixture.slnx"
BASELINE="$CONSUMER/code-quality-baseline.json"

# Never clear or write the user's NuGet cache.
export NUGET_PACKAGES="$WORK/nuget-packages"
export NUGET_HTTP_CACHE_PATH="$WORK/nuget-http-cache"
export NUGET_PLUGINS_CACHE_PATH="$WORK/nuget-plugins-cache"
export DOTNET_CLI_HOME="$WORK/dotnet-home"
unset GITHUB_STEP_SUMMARY  # only the probe that asserts the step summary sets it
mkdir -p "$FEED" "$CONSUMER" "$NUGET_PACKAGES" "$NUGET_HTTP_CACHE_PATH" "$DOTNET_CLI_HOME"
printf 'work dir: %s\n' "$WORK"

log() { printf '\n== %s ==\n' "$*"; }
assert_contains() {
  # $1: file, $2: needle, $3: label
  if ! grep -qF "$2" "$1"; then
    echo "FAIL: $3 — expected output to contain '$2'" >&2
    cat "$1" >&2
    exit 1
  fi
}
assert_exit() {
  # $1: expected exit, $2: log file, $3: label
  local want="$1" file="$2" label="$3" got="$4"
  if [ "$got" -ne "$want" ]; then
    echo "FAIL: $label — expected exit $want, got $got" >&2
    cat "$file" >&2
    exit 1
  fi
}
expect_fail() {
  # Runs a command that must fail with a specific exit code. $1: expected code,
  # $2: label. Remaining args are the command.
  local want="$1" label="$2"; shift 2
  local out="$WORK/$(echo "$label" | tr ' /' '__').log"
  set +e
  "$@" > "$out" 2>&1
  local got=$?
  set -e
  assert_exit "$want" "$out" "$label" "$got"
  LAST_LOG="$out"
}

# --- environment -----------------------------------------------------------

VERSION="$(sed -n 's|.*<Version>\(.*\)</Version>.*|\1|p' "$REPO_ROOT/Directory.Build.props")"

log "pack packages $VERSION"
dotnet pack "$REPO_ROOT/src/IIMMPACT.CodeQuality" --artifacts-path "$WORK/artifacts" -o "$FEED" -c Release -v quiet --nologo
dotnet pack "$REPO_ROOT/src/IIMMPACT.CodeQuality.Tool" --artifacts-path "$WORK/artifacts" -o "$FEED" -c Release -v quiet --nologo
ls "$FEED"/*.nupkg

cat > "$CONSUMER/NuGet.config" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<configuration>
  <packageSources>
    <add key="local" value="$FEED" />
    <add key="nuget.org" value="https://api.nuget.org/v3/index.json" />
  </packageSources>
</configuration>
EOF

cd "$CONSUMER"
dotnet new sln -n Fixture --force >/dev/null
dotnet new classlib -n Consumer -o Consumer --force >/dev/null
sed -i.bak 's|<TargetFramework>net[0-9.]*</TargetFramework>|<TargetFramework>net8.0</TargetFramework>|' Consumer/Consumer.csproj && rm Consumer/Consumer.csproj.bak
rm -f Consumer/Class1.cs
if [ -f Fixture.slnx ]; then SLN=Fixture.slnx; else SLN=Fixture.sln; fi
dotnet sln "$SLN" add Consumer/Consumer.csproj >/dev/null

cat > Consumer/Directory.Build.props <<EOF
<Project>
  <ItemGroup>
    <PackageReference Include="IIMMPACT.CodeQuality" Version="$VERSION" PrivateAssets="all" />
    <PackageReference Include="Microsoft.Extensions.Logging.Abstractions" Version="9.0.0" />
  </ItemGroup>
</Project>
EOF

dotnet new tool-manifest --force >/dev/null
dotnet tool install IIMMPACT.CodeQuality.Tool --version "$VERSION" --add-source "$FEED" >/dev/null

# --- consumer sources ------------------------------------------------------
# One violation per managed rule group plus a second S138 offender to prove
# per-declaration attribution.

cat > Consumer/Complexity26.cs <<'EOF'
// CA1502: cyclomatic complexity 26 (threshold 25).
public static class Complexity26
{
    public static int Pick(int x)
    {
        var r = 0;
        if (x == 0) r += 1;
        if (x == 1) r += 2;
        if (x == 2) r += 3;
        if (x == 3) r += 4;
        if (x == 4) r += 5;
        if (x == 5) r += 6;
        if (x == 6) r += 7;
        if (x == 7) r += 8;
        if (x == 8) r += 9;
        if (x == 9) r += 10;
        if (x == 10) r += 11;
        if (x == 11) r += 12;
        if (x == 12) r += 13;
        if (x == 13) r += 14;
        if (x == 14) r += 15;
        if (x == 15) r += 16;
        if (x == 16) r += 17;
        if (x == 17) r += 18;
        if (x == 18) r += 19;
        if (x == 19) r += 20;
        if (x == 20) r += 21;
        if (x == 21) r += 22;
        if (x == 22) r += 23;
        if (x == 23) r += 24;
        if (x > 24 && x < 100 || x < -5) r += 25;
        return r;
    }
}
EOF

cat > Consumer/NestingDepth5.cs <<'EOF'
// S134: nesting depth 5 (max 4).
public static class NestingDepth5
{
    public static int Run(int x)
    {
        var r = 0;
        var i = x;
        if (x > 0)
        {
            while (i > 0)
            {
                if (i % 2 == 0)
                {
                    for (var j = 0; j < i; j++)
                    {
                        if (j % 3 == 0)
                        {
                            r += j;
                        }
                    }
                    return r;
                }
                i--;
            }
        }
        return r;
    }
}
EOF

{
  echo "// S138: method spanning 61 counted lines (max 60)."
  echo "public static class Method61Lines"
  echo "{"
  echo "    public static int Run(int x) {"
  for i in $(seq 1 60); do
    echo "        x += $i;"
  done
  echo "        return x;"
  echo "    }"
  echo "}"
} > Consumer/Method61Lines.cs

{
  echo "// S138: second 61-line method so each declaration must be tracked alone."
  echo "public static class Method61LinesB"
  echo "{"
  echo "    public static int Run(int x) {"
  for i in $(seq 1 60); do
    echo "        x += $i;"
  done
  echo "        return x;"
  echo "    }"
  echo "}"
} > Consumer/Method61LinesB.cs

{
  echo "// S104: file with more than 400 counted lines."
  echo "public static class File401Lines"
  echo "{"
  for i in $(seq 1 405); do
    echo "    public static int M$i(int x) => x + $i;"
  done
  echo "}"
} > Consumer/File401Lines.cs

cat > Consumer/BannedApis.cs <<'EOF'
// RS0030: DateTime.Now, System.Console, and new HttpClient() are banned.
public static class BannedApis
{
    public static void Run()
    {
        var now = System.DateTime.Now;
        var offset = System.DateTimeOffset.Now;
        System.Console.WriteLine($"{now} {offset}");
        using var client = new System.Net.Http.HttpClient();
        client.Dispose();
    }
}
EOF

cat > Consumer/AsyncBlocking.cs <<'EOF'
// S4462: task.Result blocks in an async-capable member.
public static class AsyncBlocking
{
    public static int Run()
    {
        var task = System.Threading.Tasks.Task.FromResult(1);
        return task.Result;
    }
}
EOF

cat > Consumer/InterpolatedLogging.cs <<'EOF'
// CA2254: interpolated string passed to a logging template.
using Microsoft.Extensions.Logging;

public static class InterpolatedLogging
{
    public static void Run(ILogger logger, string name)
    {
        logger.LogInformation($"hello {name}");
    }
}
EOF

cat > Consumer/UnusedCode.cs <<'EOF'
// IDE0051: unused private member. IDE0052: unread private member. IDE0060: unused parameter.
public static class UnusedCode
{
    private static int _unused = 5;

    private static int _unread;

    private static int NeverCalled(int used, int unusedParameter)
    {
        return used + _unread;
    }
}
EOF

# Commit the full source so the source revision matches every compilation input.
git init -b main >/dev/null
git config user.email fixture@local
git config user.name fixture
git add -A
git commit -m "init" >/dev/null
SRC_REV=$(git rev-parse HEAD)

# --- fail-closed -----------------------------------------------------------

log "check fails without a trusted baseline"
expect_fail 1 "no baseline" dotnet iimmpact-quality check "$SLN" --base "$SRC_REV"
assert_contains "$LAST_LOG" "baseline not found" "check reports missing baseline"
assert_contains "$LAST_LOG" "schema-2 baseline" "check names the trusted baseline"

log "bootstrap proposes a baseline"
dotnet iimmpact-quality bootstrap "$SLN" --source "$SRC_REV" | tee "$WORK/bootstrap.log"
assert_contains "$WORK/bootstrap.log" "wrote code-quality-baseline.json" "bootstrap writes the file"
assert_contains "$WORK/bootstrap.log" "proposed" "bootstrap labels the output"
test -f "$BASELINE"

log "check passes with the committed baseline"
git add "$BASELINE" && git commit -m "baseline" >/dev/null
BASE_REV=$(git rev-parse HEAD)
dotnet iimmpact-quality check "$SLN" --base "$BASE_REV" | tee "$WORK/check-pass.log"
assert_contains "$WORK/check-pass.log" "PASS" "check passes"

log "a candidate-edited baseline cannot self-approve"
# Raise a ceiling only in the working tree. Candidate baselines must themselves be
# reductions of the trusted baseline, even when source is unchanged.
python3 - <<'PY'
import json
path = "code-quality-baseline.json"
with open(path) as f:
    data = json.load(f)
for a in data["allowances"]:
    if a["rule"] == "S138" and a.get("kind") == "metric":
        a["ceiling"] += 10
with open(path, "w") as f:
    json.dump(data, f, indent=2)
PY
expect_fail 1 "candidate baseline edit" dotnet iimmpact-quality check "$SLN" --base "$BASE_REV"
assert_contains "$LAST_LOG" "not a reduction" "candidate-only inflation is rejected"
cp "$BASELINE" "$WORK/forged-baseline.json"
expect_fail 1 "candidate baseline reduction" dotnet iimmpact-quality baseline "$SLN" --base "$BASE_REV"
assert_contains "$LAST_LOG" "not a reduction" "baseline refuses forged candidate"
cmp -s "$BASELINE" "$WORK/forged-baseline.json" || { echo "FAIL: refused baseline changed the file" >&2; exit 1; }
git checkout -- "$BASELINE"

log "bootstrap refuses a source-revision compile-set removal"
mv "$BASELINE" "$WORK/approved-baseline.json"
python3 - <<'PY'
path = "Consumer/Consumer.csproj"
text = open(path).read()
text = text.replace("</Project>", '  <ItemGroup><Compile Remove="BannedApis.cs" /></ItemGroup>\n</Project>')
open(path, "w").write(text)
PY
expect_fail 1 "bootstrap compile removal" dotnet iimmpact-quality bootstrap "$SLN" --source "$SRC_REV"
assert_contains "$LAST_LOG" "differs" "bootstrap rejects a changed compile set"
git checkout -- Consumer/Consumer.csproj
mv "$WORK/approved-baseline.json" "$BASELINE"

log "a malformed committed baseline is rejected"
git stash -q >/dev/null 2>&1 || true
python3 - <<'PY'
path = "code-quality-baseline.json"
with open(path) as f:
    data = f.read()
with open(path, "w") as f:
    f.write('{ "Consumer/Foo.cs": { "S134": { "count": 1 } } }')
PY
git add "$BASELINE" && git commit -m "aggregate schema" >/dev/null
AGG_REV=$(git rev-parse HEAD)
expect_fail 2 "aggregate baseline" dotnet iimmpact-quality check "$SLN" --base "$AGG_REV"
assert_contains "$LAST_LOG" "build, configuration or tool problem" "invalid baseline exit 2 explains it is not a code finding"
assert_contains "$LAST_LOG" "invalid baseline" "aggregate schema is rejected"
git reset --hard "$BASE_REV" >/dev/null

# --- per-declaration enforcement --------------------------------------------

log "metric growth inside the same declaration fails"
python3 - <<'PY'
path = "Consumer/Method61Lines.cs"
with open(path) as f:
    lines = f.readlines()
# Insert 10 more statements before the final x += 60 so the method measures 71.
idx = next(i for i, l in enumerate(lines) if "x += 60;" in l)
lines[idx:idx] = [f"        x += {60 + i};\n" for i in range(1, 11)]
with open(path, "w") as f:
    f.writelines(lines)
PY
expect_fail 1 "growth inside allowance" dotnet iimmpact-quality check "$SLN" --base "$BASE_REV"
assert_contains "$LAST_LOG" "Method61Lines" "growth is attributed to the method"
assert_contains "$LAST_LOG" "S138" "growth reports the rule"
assert_contains "$LAST_LOG" "exceeds approved ceiling" "ordinary source growth reports its metric ceiling"
git checkout -- Consumer/Method61Lines.cs

log "same metric in a sibling declaration fails"
{
  echo "// S138: a second 61-line method in a different declaration."
  echo "public static class Method61LinesNew"
  echo "{"
  echo "    public static int Run(int x) {"
  for i in $(seq 1 60); do
    echo "        x += $i;"
  done
  echo "        return x;"
  echo "    }"
  echo "}"
} > Consumer/Method61LinesNew.cs
expect_fail 1 "sibling allowance does not transfer" dotnet iimmpact-quality check "$SLN" --base "$BASE_REV"
assert_contains "$LAST_LOG" "Method61LinesNew" "new declaration fails"
rm Consumer/Method61LinesNew.cs

log "an analyzer-recognized generated filename cannot hide new debt"
sed 's/Method61Lines/HiddenDesigner/' Consumer/Method61Lines.cs > Consumer/Hidden.designer.cs
expect_fail 1 "designer generated bypass" dotnet iimmpact-quality check "$SLN" --base "$BASE_REV"
assert_contains "$LAST_LOG" "generated compile input" "unapproved designer source is rejected"
rm Consumer/Hidden.designer.cs

log "frozen scope digest change fails"
python3 - <<'PY'
path = "Consumer/NestingDepth5.cs"
with open(path) as f:
    text = f.read()
text = text.replace("r += j;", "r += j + 1;")
with open(path, "w") as f:
    f.write(text)
PY
expect_fail 1 "edited frozen scope" dotnet iimmpact-quality check "$SLN" --base "$BASE_REV"
assert_contains "$LAST_LOG" "NestingDepth5" "edited scope is attributed"
assert_contains "$LAST_LOG" "S134" "edited scope reports S134"
git checkout -- Consumer/NestingDepth5.cs

log "mixed causes are grouped, hinted and summarised"
python3 - <<'PY'
path = "Consumer/Method61Lines.cs"
with open(path) as f:
    lines = f.readlines()
idx = next(i for i, l in enumerate(lines) if "x += 60;" in l)
lines[idx:idx] = [f"        x += {60 + i};\n" for i in range(1, 11)]
with open(path, "w") as f:
    f.writelines(lines)
path = "Consumer/NestingDepth5.cs"
with open(path) as f:
    text = f.read()
with open(path, "w") as f:
    f.write(text.replace("r += j;", "r += j + 1;"))
PY
{
  echo "public static class Method61LinesMixed"
  echo "{"
  echo "    public static int Run(int x) {"
  for i in $(seq 1 60); do
    echo "        x += $i;"
  done
  echo "        return x;"
  echo "    }"
  echo "}"
} > Consumer/Method61LinesMixed.cs
SUMMARY="$WORK/step-summary.md"
rm -f "$SUMMARY"
GITHUB_STEP_SUMMARY="$SUMMARY" expect_fail 1 "mixed causes" dotnet iimmpact-quality check "$SLN" --base "$BASE_REV"
assert_contains "$LAST_LOG" "New diagnostics (" "new diagnostics group header"
assert_contains "$LAST_LOG" "Metrics above approved ceiling (1): " "metric group header"
assert_contains "$LAST_LOG" "Frozen scopes changed (" "frozen scope group header"
assert_contains "$LAST_LOG" "Reproduce locally: dotnet iimmpact-quality check $SLN --base $BASE_REV" "reproduce command"
assert_contains "$LAST_LOG" "error S138: " "per-line diagnostic format is unchanged"
line_of() { grep -n "$1" "$LAST_LOG" | head -n 1 | cut -d: -f1; }
[ "$(line_of 'New diagnostics (')" -lt "$(line_of 'Metrics above approved ceiling (')" ] \
  && [ "$(line_of 'Metrics above approved ceiling (')" -lt "$(line_of 'Frozen scopes changed (')" ] \
  || { echo "FAIL: groups are out of order" >&2; cat "$LAST_LOG" >&2; exit 1; }
tail -n 1 "$LAST_LOG" | grep -Eq '^FAIL: [0-9]+ violation\(s\) over baseline [0-9a-f]{12}$' \
  || { echo "FAIL: last line is not the stable FAIL line" >&2; cat "$LAST_LOG" >&2; exit 1; }
assert_contains "$SUMMARY" "| Location | Rule | Declaration | Detail |" "step summary table"
assert_contains "$SUMMARY" "### Metrics above approved ceiling (1)" "step summary group heading"
assert_contains "$SUMMARY" "Method61LinesMixed" "step summary lists the new declaration"
echo "-- grouped output --"; cat "$LAST_LOG"; echo "-- step summary --"; cat "$SUMMARY"
git checkout -- Consumer/Method61Lines.cs Consumer/NestingDepth5.cs
rm Consumer/Method61LinesMixed.cs

log "a comment inside a frozen owner does not move its token anchor"
python3 - <<'PY'
path = "Consumer/NestingDepth5.cs"
text = open(path).read().replace("var r = 0;", "// token-free comment inside owner\n        var r = 0;")
open(path, "w").write(text)
PY
dotnet iimmpact-quality check "$SLN" --base "$BASE_REV" | tee "$WORK/check-inner-comment.log"
assert_contains "$WORK/check-inner-comment.log" "PASS" "owner-internal trivia remains stable"
git checkout -- Consumer/NestingDepth5.cs

log "a comment added above a violation does not invalidate it"
# Frozen sites are token positions, so a preceding comment must still pass while
# the declaration's tokens are unchanged.
python3 - <<'PY'
path = "Consumer/NestingDepth5.cs"
with open(path) as f:
    text = f.read()
text = text.replace("// S134: nesting depth 5 (max 4).", "// S134: nesting depth 5 (max 4).\n// inserted comment\n// another comment", 1)
with open(path, "w") as f:
    f.write(text)
PY
dotnet iimmpact-quality check "$SLN" --base "$BASE_REV" | tee "$WORK/check-comment.log"
assert_contains "$WORK/check-comment.log" "PASS" "comment-only edit still passes"
git checkout -- Consumer/NestingDepth5.cs

# --- single-target framework change ------------------------------------------

log "a single-target retarget keeps the trusted allowances"
sed -i.bak 's|<TargetFramework>net8.0</TargetFramework>|<TargetFramework>net9.0</TargetFramework>|' Consumer/Consumer.csproj && rm Consumer/Consumer.csproj.bak
grep -q '<TargetFramework>net9.0</TargetFramework>' Consumer/Consumer.csproj \
  || { echo "FAIL: fixture project was not retargeted" >&2; exit 1; }
expect_fail 1 "retarget with the old baseline keys" dotnet iimmpact-quality check "$SLN" --base "$BASE_REV"
assert_contains "$LAST_LOG" "not a reduction" "a candidate still keyed to the old framework is not a reduction"
sed -i.bak 's|"tfm": "net8.0"|"tfm": "net9.0"|' "$BASELINE" && rm "$BASELINE.bak"
dotnet iimmpact-quality check "$SLN" --base "$BASE_REV" | tee "$WORK/check-retarget.log"
assert_contains "$WORK/check-retarget.log" "Consumer/Consumer.csproj: trusted baseline net8.0 applied to net9.0" "retarget is reported"
assert_contains "$WORK/check-retarget.log" "PASS" "re-keyed baseline passes after the retarget"

log "growth after a retarget still fails"
python3 - <<'PY2'
path = "Consumer/Method61Lines.cs"
with open(path) as f:
    lines = f.readlines()
idx = next(i for i, l in enumerate(lines) if "x += 60;" in l)
lines[idx:idx] = [f"        x += {60 + i};\n" for i in range(1, 11)]
with open(path, "w") as f:
    f.writelines(lines)
PY2
expect_fail 1 "growth after retarget" dotnet iimmpact-quality check "$SLN" --base "$BASE_REV"
assert_contains "$LAST_LOG" "exceeds approved ceiling" "growth after the retarget reports its ceiling"
git checkout -- Consumer/Method61Lines.cs

log "a raised ceiling after a retarget fails"
cp "$BASELINE" "$WORK/retargeted-baseline.json"
python3 - <<'PY2'
import json
path = "code-quality-baseline.json"
with open(path) as f:
    data = json.load(f)
for a in data["allowances"]:
    if a["rule"] == "S138" and a.get("kind") == "metric":
        a["ceiling"] += 10
with open(path, "w") as f:
    json.dump(data, f, indent=2)
PY2
expect_fail 1 "raised ceiling after retarget" dotnet iimmpact-quality check "$SLN" --base "$BASE_REV"
assert_contains "$LAST_LOG" "not a reduction" "a raised ceiling after the retarget is rejected"
cp "$WORK/retargeted-baseline.json" "$BASELINE"

log "baseline reduces a retargeted project"
rm Consumer/Method61LinesB.cs
dotnet iimmpact-quality baseline "$SLN" --base "$BASE_REV" | tee "$WORK/baseline-retarget.log"
assert_contains "$WORK/baseline-retarget.log" "applied to net9.0" "baseline reports the retarget"
assert_contains "$WORK/baseline-retarget.log" "reduced" "baseline reduces after the retarget"
dotnet iimmpact-quality check "$SLN" --base "$BASE_REV" | tee "$WORK/check-retarget-shrink.log"
assert_contains "$WORK/check-retarget-shrink.log" "PASS" "reduced baseline passes after the retarget"
git reset --hard "$BASE_REV" >/dev/null

# --- policy fail-closed -----------------------------------------------------

log "uppercase NONE in .editorconfig fails"
cat > Consumer/.editorconfig <<'EOF'
root = true

[*.cs]
dotnet_diagnostic.S134.severity = NONE
EOF
expect_fail 2 "editorconfig NONE" dotnet iimmpact-quality check "$SLN" --base "$BASE_REV"
assert_contains "$LAST_LOG" "S134" "weakened rule named"
assert_contains "$LAST_LOG" "effective severity" "effective weakening is named"
rm Consumer/.editorconfig

log "NoWarn on a managed rule fails"
cat > Consumer/Consumer.csproj <<'EOF'
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <TargetFramework>net8.0</TargetFramework>
    <ImplicitUsings>enable</ImplicitUsings>
    <Nullable>enable</Nullable>
    <NoWarn>S138;CS1591</NoWarn>
  </PropertyGroup>
</Project>
EOF
expect_fail 2 "NoWarn managed rule" dotnet iimmpact-quality check "$SLN" --base "$BASE_REV"
assert_contains "$LAST_LOG" "S138" "NoWarn rule named"
assert_contains "$LAST_LOG" "actual csc command line" "NoWarn reaches the compiler command line"
# Restore the project.
git checkout -- Consumer/Consumer.csproj

log "code-style analyzer execution is required"
cat > Consumer/Consumer.csproj <<'EOF'
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <TargetFramework>net8.0</TargetFramework>
    <ImplicitUsings>enable</ImplicitUsings>
    <Nullable>enable</Nullable>
    <EnforceCodeStyleInBuild>false</EnforceCodeStyleInBuild>
  </PropertyGroup>
</Project>
EOF
expect_fail 2 "code-style analyzers disabled" dotnet iimmpact-quality check "$SLN" --base "$BASE_REV"
assert_contains "$LAST_LOG" "IDE0051" "missing code-style sentinel is named"
git checkout -- Consumer/Consumer.csproj

log "a fake generated exclusion fails"
cat > Consumer/Consumer.csproj <<'EOF'
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <TargetFramework>net8.0</TargetFramework>
    <ImplicitUsings>enable</ImplicitUsings>
    <Nullable>enable</Nullable>
  </PropertyGroup>
  <ItemGroup>
    <Compile Include="obj/Fake.g.cs" />
  </ItemGroup>
</Project>
EOF
mkdir -p Consumer/obj
cat > Consumer/obj/Fake.g.cs <<'EOF'
// Not compiler-generated; a hand-planted file under obj.
public static class Fake { }
EOF
expect_fail 1 "fake generated marker" dotnet iimmpact-quality check "$SLN" --base "$BASE_REV"
assert_contains "$LAST_LOG" "generated compile input" "fake exclusion rejected"
rm -f Consumer/obj/Fake.g.cs
git checkout -- Consumer/Consumer.csproj

log "missing evidence for an expected existing TFM fails analysis"
cat > Consumer/Consumer.csproj <<'EOF'
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <TargetFrameworks>net8.0;net9.0</TargetFrameworks>
    <ImplicitUsings>enable</ImplicitUsings>
    <Nullable>enable</Nullable>
  </PropertyGroup>
  <Target Name="DeleteExpectedEvidence" AfterTargets="IimmpactQualityWriteScanEvidence" Condition="'$(TargetFramework)' == 'net9.0'">
    <Delete Files="$(IimmpactQualitySarifDir)\scan.txt" />
  </Target>
</Project>
EOF
expect_fail 2 "missing existing TFM evidence" dotnet iimmpact-quality check "$SLN" --base "$BASE_REV"
assert_contains "$LAST_LOG" "net9.0" "missing evidence names the expected TFM"
git checkout -- Consumer/Consumer.csproj

# --- scan completeness ------------------------------------------------------

log "missing TFM compilation fails"
cat > Consumer/Consumer.csproj <<'EOF'
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <TargetFrameworks>net8.0;net9.0</TargetFrameworks>
    <ImplicitUsings>enable</ImplicitUsings>
    <Nullable>enable</Nullable>
  </PropertyGroup>
</Project>
EOF
expect_fail 1 "missing TFM" dotnet iimmpact-quality check "$SLN" --base "$BASE_REV"
assert_contains "$LAST_LOG" "net9.0" "missing TFM is named"
assert_contains "$LAST_LOG" "no baseline allowance" "unbaselined TFM violations fail"
git checkout -- Consumer/Consumer.csproj

log "analyzers disabled fails"
# The tool rebuilds the solution itself, so the skip must come from the project:
# RunAnalyzersDuringBuild=false in the csproj makes the tool's own build skip
# analyzers and the evidence records it.
cat > Consumer/Consumer.csproj <<'EOF'
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <TargetFramework>net8.0</TargetFramework>
    <ImplicitUsings>enable</ImplicitUsings>
    <Nullable>enable</Nullable>
    <RunAnalyzersDuringBuild>false</RunAnalyzersDuringBuild>
  </PropertyGroup>
</Project>
EOF
expect_fail 2 "analyzers disabled" dotnet iimmpact-quality check "$SLN" --base "$BASE_REV"
assert_contains "$LAST_LOG" "skipped analyzers" "analyzer skip is named"
git checkout -- Consumer/Consumer.csproj

log "malformed SARIF fails"
# The tool rebuilds and rewrites the SARIF itself, so corruption must be injected
# during the tool's own build: a project target overwrites the log after evidence
# is written.
cat > Consumer/Consumer.csproj <<'EOF'
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <TargetFramework>net8.0</TargetFramework>
    <ImplicitUsings>enable</ImplicitUsings>
    <Nullable>enable</Nullable>
  </PropertyGroup>
  <Target Name="CorruptSarif" AfterTargets="IimmpactQualityWriteScanEvidence">
    <WriteLinesToFile File="$(IimmpactQualitySarifDir)\scan.sarif"
                      Lines="not json" Overwrite="true" />
  </Target>
</Project>
EOF
expect_fail 2 "malformed SARIF" dotnet iimmpact-quality check "$SLN" --base "$BASE_REV"
assert_contains "$LAST_LOG" "build, configuration or tool problem" "scan failure exit 2 explains it is not a code finding"
assert_contains "$LAST_LOG" "malformed SARIF" "malformed SARIF named"
git checkout -- Consumer/Consumer.csproj

log "analyzer failure fails"
# Same injection point: an AD0001 result appended after the real log is written
# proves analyzer crashes fail the gate.
cat > Consumer/Consumer.csproj <<'EOF'
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <TargetFramework>net8.0</TargetFramework>
    <ImplicitUsings>enable</ImplicitUsings>
    <Nullable>enable</Nullable>
  </PropertyGroup>
  <Target Name="InjectAnalyzerFailure" AfterTargets="IimmpactQualityWriteScanEvidence">
    <Exec Command="python3 -c &quot;import json; p=r'$(IimmpactQualitySarifDir)/scan.sarif'; d=json.load(open(p)); d['runs'][0]['results'].append({'ruleId':'AD0001','level':'warning','message':{'text':'Analyzer threw'},'locations':[]}); json.dump(d, open(p,'w'))&quot;" />
  </Target>
</Project>
EOF
expect_fail 2 "analyzer failure" dotnet iimmpact-quality check "$SLN" --base "$BASE_REV"
assert_contains "$LAST_LOG" "AD0001" "analyzer failure named"
git checkout -- Consumer/Consumer.csproj

# --- regenerated baseline ----------------------------------------------------

log "baseline reduction lowers debt"
rm Consumer/Method61LinesB.cs
dotnet iimmpact-quality baseline "$SLN" --base "$BASE_REV" | tee "$WORK/baseline-shrink.log"
assert_contains "$WORK/baseline-shrink.log" "reduced" "baseline reports the reduction"
dotnet iimmpact-quality check "$SLN" --base "$BASE_REV" | tee "$WORK/check-shrink.log"
assert_contains "$WORK/check-shrink.log" "PASS" "reduced baseline still passes"

# --- clean scan passes -------------------------------------------------------

log "an empty clean compilation passes"
rm -rf Consumer/bin Consumer/obj
# Keep only a trivially clean source.
for f in Consumer/*.cs; do
  case "$(basename "$f")" in
    BannedApis.cs|Complexity26.cs|NestingDepth5.cs|Method61Lines.cs|File401Lines.cs|AsyncBlocking.cs|InterpolatedLogging.cs|UnusedCode.cs) rm "$f" ;;
  esac
done
cat > Consumer/Clean.cs <<'EOF'
public static class Clean
{
    public static int Add(int a, int b) => a + b;
}
EOF
rm -f "$BASELINE"
git add -A && git commit -m "clean" >/dev/null
CLEAN_REV=$(git rev-parse HEAD)
dotnet iimmpact-quality bootstrap "$SLN" --source "$CLEAN_REV" | tee "$WORK/bootstrap-clean.log"
assert_contains "$WORK/bootstrap-clean.log" "wrote code-quality-baseline.json" "clean bootstrap writes the file"
git add "$BASELINE" && git commit -m "clean baseline" >/dev/null
dotnet iimmpact-quality check "$SLN" --base "$(git rev-parse HEAD)" | tee "$WORK/check-clean.log"
assert_contains "$WORK/check-clean.log" "PASS" "clean scan passes"
CLEAN_BASE=$(git rev-parse HEAD)

# --- correctness rules: each fails with its ID, then passes once fixed --------

for rule in $(python3 "$REPO_ROOT/scripts/rule-cases.py" list); do
  log "$rule fails, then passes when fixed"
  python3 "$REPO_ROOT/scripts/rule-cases.py" "$rule" bad Consumer/RuleProbe.cs
  expect_fail 1 "$rule bad" dotnet iimmpact-quality check "$SLN" --base "$CLEAN_BASE"
  assert_contains "$LAST_LOG" "Consumer/RuleProbe.cs(" "$rule failure has a file location"
  assert_contains "$LAST_LOG" "error $rule:" "$rule is reported as a gate error"
  python3 "$REPO_ROOT/scripts/rule-cases.py" "$rule" good Consumer/RuleProbe.cs
  dotnet iimmpact-quality check "$SLN" --base "$CLEAN_BASE" > "$WORK/$rule-good.log" 2>&1 \
    || { echo "FAIL: corrected $rule source does not pass" >&2; cat "$WORK/$rule-good.log" >&2; exit 1; }
  assert_contains "$WORK/$rule-good.log" "PASS" "corrected $rule source passes"
done

log "#nullable disable cannot hide nullable debt"
python3 "$REPO_ROOT/scripts/rule-cases.py" CS8602 bad Consumer/RuleProbe.cs
printf '#nullable disable\n%s' "$(cat Consumer/RuleProbe.cs)" > Consumer/RuleProbe.cs
expect_fail 2 "nullable disable" dotnet iimmpact-quality check "$SLN" --base "$CLEAN_BASE"
assert_contains "$LAST_LOG" "#nullable disable suppresses managed nullable rules" "nullable directive named"

log "a project without nullable analysis fails"
rm Consumer/RuleProbe.cs
sed -i.bak 's|<Nullable>enable</Nullable>|<Nullable>disable</Nullable>|' Consumer/Consumer.csproj && rm Consumer/Consumer.csproj.bak
expect_fail 2 "nullable disabled project" dotnet iimmpact-quality check "$SLN" --base "$CLEAN_BASE"
assert_contains "$LAST_LOG" "missing fresh CS8602 analyzer execution sentinel" "nullable sentinel named"
git checkout -- Consumer/Consumer.csproj

# --- ways to move or hide a diagnostic ---------------------------------------

log "#line cannot move or hide diagnostics"
python3 "$REPO_ROOT/scripts/rule-cases.py" CA2000 bad Consumer/RuleProbe.cs
printf '#line hidden\n%s\n#line default\n' "$(cat Consumer/RuleProbe.cs)" > Consumer/RuleProbe.cs
expect_fail 2 "line hidden" dotnet iimmpact-quality check "$SLN" --base "$CLEAN_BASE"
assert_contains "$LAST_LOG" "#line directives move or hide diagnostics" "#line directive named"

log "dotnet_code_quality options cannot exclude managed diagnostics"
python3 "$REPO_ROOT/scripts/rule-cases.py" CA2000 bad Consumer/RuleProbe.cs
printf 'root = true\n[*.cs]\ndotnet_code_quality.CA2000.excluded_symbol_names = Run\n' > Consumer/.editorconfig
expect_fail 2 "analyzer option exclusion" dotnet iimmpact-quality check "$SLN" --base "$CLEAN_BASE"
assert_contains "$LAST_LOG" "dotnet_code_quality.ca2000.excluded_symbol_names" "weakening option named"
rm Consumer/.editorconfig

log "an aliased GeneratedCode attribute still needs an approved exclusion"
cat > Consumer/RuleProbe.cs <<'EOF'
using GC = System.CodeDom.Compiler.GeneratedCodeAttribute;

[GC("tool", "1")]
public class AliasProbe { public void Run() { var item = new AliasResource(); item.Touch(); } }
public sealed class AliasResource : System.IDisposable { public void Touch() {} public void Dispose() {} }
EOF
expect_fail 1 "aliased generated attribute" dotnet iimmpact-quality check "$SLN" --base "$CLEAN_BASE"
assert_contains "$LAST_LOG" "generated compile input is not approved" "aliased attribute treated as generated"
rm Consumer/RuleProbe.cs

log "every file Roslyn or Sonar treats as generated needs an approved exclusion"
LEAK='public class LeakProbe { public void Run() { var item = new LeakResource(); item.Touch(); } }
public sealed class LeakResource : System.IDisposable { public void Touch() {} public void Dispose() {} }'
for variant in TemporaryGeneratedFile_Probe.cs Probe_generated.cs Probe.g.extra.cs header attribute suffix-alias; do
  file=Consumer/RuleProbe.cs
  case "$variant" in
    header) printf '// Mapper generated by hand\n%s\n' "$LEAK" > "$file" ;;
    attribute) printf '[System.Diagnostics.DebuggerNonUserCode]\n%s\n' "$LEAK" > "$file" ;;
    suffix-alias) printf 'using GenAttribute = System.CodeDom.Compiler.GeneratedCodeAttribute;\n[Gen("tool", "1")]\n%s\n' "$LEAK" > "$file" ;;
    *) file="Consumer/$variant"; printf '%s\n' "$LEAK" > "$file" ;;
  esac
  expect_fail 1 "generated $variant" dotnet iimmpact-quality check "$SLN" --base "$CLEAN_BASE"
  assert_contains "$LAST_LOG" "generated compile input is not approved" "$variant is treated as generated"
  rm "$file"
done

log "an F# reference that gets the package from Directory.Build.props is built, not analyzed"
mkdir -p Consumer/FSharpLib
cat > Consumer/FSharpLib/FSharpLib.fsproj <<'EOF'
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup><TargetFramework>net8.0</TargetFramework></PropertyGroup>
  <ItemGroup><Compile Include="Library.fs" /></ItemGroup>
</Project>
EOF
printf 'namespace FSharpLib\ntype Operations() =\n    static member Double (value: int) = value * 2\n' > Consumer/FSharpLib/Library.fs
sed -i.bak 's|</Project>|  <ItemGroup><ProjectReference Include="FSharpLib/FSharpLib.fsproj" /></ItemGroup>\n</Project>|' Consumer/Consumer.csproj && rm Consumer/Consumer.csproj.bak
cat > Consumer/UsesFSharp.cs <<'EOF'
public static class UsesFSharp
{
    public static int Run(int value) => FSharpLib.Operations.Double(value);
}
EOF
dotnet iimmpact-quality check "$SLN" --base "$CLEAN_BASE" > "$WORK/check-fsharp.log" 2>&1 \
  || { echo "FAIL: C# project with an F# reference" >&2; cat "$WORK/check-fsharp.log" >&2; exit 1; }
assert_contains "$WORK/check-fsharp.log" "PASS" "F# reference is built and skipped"
rm -rf Consumer/FSharpLib Consumer/UsesFSharp.cs
git checkout -- Consumer/Consumer.csproj

log "build-written obj files pass only when they hold nothing but assembly attributes"
for kind in attributes code; do
  if [ "$kind" = attributes ]; then body='[assembly: System.Reflection.AssemblyMetadata("probe", "1")]'; else body='public class ObjProbe { public System.DateTime Now() => System.DateTime.Now; }'; fi
  # Escape for an MSBuild item attribute: quotes for XML, ';' so it is not a list separator.
  body="$(printf '%s' "$body" | sed -e 's/;/%3B/g' -e 's/"/\&quot;/g')"
  cat > Consumer/Directory.Build.targets <<EOF
<Project>
  <Target Name="WriteObjProbe" BeforeTargets="CoreCompile">
    <WriteLinesToFile File="\$(IntermediateOutputPath)ObjProbe.cs" Lines="// &lt;auto-generated/&gt;;$body" Overwrite="true" />
    <ItemGroup><Compile Include="\$(IntermediateOutputPath)ObjProbe.cs" /></ItemGroup>
  </Target>
</Project>
EOF
  if [ "$kind" = attributes ]; then
    dotnet iimmpact-quality check "$SLN" --base "$CLEAN_BASE" > "$WORK/check-obj-attributes.log" 2>&1 \
      || { echo "FAIL: assembly-attribute obj file" >&2; cat "$WORK/check-obj-attributes.log" >&2; exit 1; }
    assert_contains "$WORK/check-obj-attributes.log" "PASS" "assembly-attribute obj file is treated as SDK output"
  else
    expect_fail 2 "obj file with code" dotnet iimmpact-quality check "$SLN" --base "$CLEAN_BASE"
    assert_contains "$LAST_LOG" "generated compile input is outside the solution repository" "obj file with code is rejected"
  fi
done
rm Consumer/Directory.Build.targets

log "an older NetAnalyzers package cannot drop newer rules"
sed -i.bak 's|</Project>|  <ItemGroup><PackageReference Include="Microsoft.CodeAnalysis.NetAnalyzers" Version="8.0.0" PrivateAssets="all" /></ItemGroup>\n</Project>|' Consumer/Consumer.csproj && rm Consumer/Consumer.csproj.bak
expect_fail 2 "old NetAnalyzers" dotnet iimmpact-quality check "$SLN" --base "$CLEAN_BASE"
assert_contains "$LAST_LOG" "missing fresh CA2022 analyzer execution sentinel" "CA2022 sentinel named"
git checkout -- Consumer/Consumer.csproj

log "a clean TreatWarningsAsErrors project passes"
sed -i.bak 's|<Nullable>enable</Nullable>|<Nullable>enable</Nullable>\n    <TreatWarningsAsErrors>true</TreatWarningsAsErrors>|' Consumer/Consumer.csproj && rm Consumer/Consumer.csproj.bak
dotnet iimmpact-quality check "$SLN" --base "$CLEAN_BASE" > "$WORK/check-twae.log" 2>&1 \
  || { echo "FAIL: clean TreatWarningsAsErrors project" >&2; cat "$WORK/check-twae.log" >&2; exit 1; }
assert_contains "$WORK/check-twae.log" "PASS" "warnings-as-errors consumer passes"
git checkout -- Consumer/Consumer.csproj

log "standalone test projects are skipped while test-marked shipped dependencies stay analyzed"
mkdir -p ConsumerTests
cat > ConsumerTests/ConsumerTests.csproj <<'EOF'
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <TargetFramework>net8.0</TargetFramework>
    <IsTestProject>true</IsTestProject>
  </PropertyGroup>
  <ItemGroup>
    <ProjectReference Include="../Consumer/Consumer.csproj" />
  </ItemGroup>
</Project>
EOF
printf 'public static class TestDebt { public static System.DateTime Now() => System.DateTime.Now; }\n' > ConsumerTests/TestDebt.cs
dotnet sln "$SLN" add ConsumerTests/ConsumerTests.csproj >/dev/null
dotnet iimmpact-quality check "$SLN" --base "$CLEAN_BASE" > "$WORK/check-skip-tests.log" 2>&1 \
  || { echo "FAIL: standalone test project should be skipped" >&2; cat "$WORK/check-skip-tests.log" >&2; exit 1; }
assert_contains "$WORK/check-skip-tests.log" "PASS" "standalone test project is skipped"
dotnet sln "$SLN" remove ConsumerTests/ConsumerTests.csproj >/dev/null
rm -rf ConsumerTests

mkdir -p Consumer/FakeTestDep
cat > Consumer/FakeTestDep/FakeTestDep.csproj <<'EOF'
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <TargetFramework>net8.0</TargetFramework>
    <Nullable>enable</Nullable>
    <IsTestProject>true</IsTestProject>
  </PropertyGroup>
</Project>
EOF
printf 'public static class FakeTestDepDebt { public static System.DateTime Now() => System.DateTime.Now; }\n' > Consumer/FakeTestDep/FakeTestDepDebt.cs
sed -i.bak 's|</Project>|  <ItemGroup><ProjectReference Include="FakeTestDep/FakeTestDep.csproj" /></ItemGroup>\n</Project>|' Consumer/Consumer.csproj && rm Consumer/Consumer.csproj.bak
expect_fail 1 "test-marked dependency referenced by shipped code" dotnet iimmpact-quality check "$SLN" --base "$CLEAN_BASE"
assert_contains "$LAST_LOG" "RS0030" "shipped dependency with IsTestProject=true is still analyzed"
rm -rf Consumer/FakeTestDep
git checkout -- Consumer/Consumer.csproj "$SLN"

log "ALL CHECKS PASSED"
