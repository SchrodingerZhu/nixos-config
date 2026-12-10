# pi from numtide/llm-agents.nix, set to a newer upstream release. The build
# is theirs; only the version, the npm tarball and its lock file change.
# package-lock.json: `npm install --package-lock-only --ignore-scripts` in the
# unpacked tarball, with npm-shrinkwrap.json removed (as upstream does).
{
  pi,
  fetchurl,
  fetchNpmDeps,
  runCommand,
}:
let
  version = "1.9.0";
  src = runCommand "pi-src-with-lock" { } ''
    mkdir -p $out
    tar -xzf ${
      fetchurl {
        url = "https://registry.npmjs.org/@earendil-works/pi-coding-agent/-/pi-coding-agent-${version}.tgz";
        hash = "sha256-HnPYPov2mIeJOjvq/A5frPLyVHcvlxzTTqh2exkva90=";
      }
    } -C $out --strip-components=1
    rm -f $out/npm-shrinkwrap.json
    cp ${./package-lock.json} $out/package-lock.json
  '';
in
pi.overrideAttrs {
  inherit version src;
  npmDeps = fetchNpmDeps {
    inherit src;
    name = "pi-${version}-npm-deps";
    fetcherVersion = 2;
    hash = "sha256-A+2LJGFoDGbfBa3027oKF8/Tju39F3kf3WcrMQl22P0=";
  };
}
