"""Exercise the onboarding change on real stripped universal Mach-O fixtures.

The three API names belong to our harmless test dylib, not Apple's frameworks.
No real permission request or network connection is made.
"""
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from agent_freigaben import prepare_agent


@unittest.skipUnless(sys.platform == "darwin", "Native Mach-O execution requires macOS")
class NativeAgentPermissionTests(unittest.TestCase):
    def test_stripped_universal_agent_no_longer_calls_automatic_onboarding(self):
        with tempfile.TemporaryDirectory(prefix="zoomsoft-agent-privacy-") as directory:
            root = Path(directory)
            library = root / "Testfreigaben.dylib"
            source = root / "onboarding.c"
            source.write_text('''static int requests;
void CGRequestScreenCaptureAccess(void) { ++requests; }
void AXIsProcessTrustedWithOptions(void) { ++requests; }
void LSOpenCFURLRef(void) { ++requests; }
int probe_count(void) { return requests; }
''')
            common = ["/usr/bin/xcrun", "clang", "-arch", "x86_64", "-arch", "arm64",
                      "-mmacosx-version-min=15.0", "-O2", "-Wall", "-Wextra", "-Werror"]
            subprocess.run(common + ["-dynamiclib", str(source), "-install_name",
                                     "@executable_path/Testfreigaben.dylib", "-o", str(library)], check=True)
            source.write_text('''extern void CGRequestScreenCaptureAccess(void);
extern void AXIsProcessTrustedWithOptions(void);
extern void LSOpenCFURLRef(void);
extern int probe_count(void);
__attribute__((noinline,optnone,used)) void kvm_check_permission(void) {
    CGRequestScreenCaptureAccess(); AXIsProcessTrustedWithOptions(); LSOpenCFURLRef();
}
int main(void) { kvm_check_permission(); return probe_count() ? 42 : 0; }
''')
            agent = root / "meshagent"
            subprocess.run(common + [str(source), str(library), "-o", str(agent)], check=True)
            subprocess.run(["/usr/bin/xcrun", "strip", str(agent)], check=True)
            for binary in (library, agent):
                subprocess.run(["/usr/bin/codesign", "--force", "--sign", "-", str(binary)], check=True)
            self.assertEqual(subprocess.run([str(agent)]).returncode, 42)
            changes = prepare_agent(agent)
            self.assertEqual({item["arch"] for item in changes}, {"x86_64", "arm64"})
            subprocess.run(["/usr/bin/codesign", "--force", "--sign", "-", str(agent)], check=True)
            subprocess.run(["/usr/bin/codesign", "--verify", "--strict", "--all-architectures", str(agent)], check=True)
            self.assertEqual(subprocess.run([str(agent)]).returncode, 0)


if __name__ == "__main__":
    unittest.main(verbosity=2)
