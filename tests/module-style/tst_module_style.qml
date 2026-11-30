import QtQuick
import QtTest
import "../../src/quickshell/bar/ModuleStyle.js" as M

TestCase {
    name: "ModuleStyle"

    function test_sanitize_rejects_invalid() {
        var clean = M.sanitize({
            kb: { background: "#112233", accent: "red", radius: 10, bogus: "#FFFFFF" },
            bad: { background: 42 },
            broken: "nope"
        });
        compare(clean.kb.background, "#112233");
        compare(clean.kb.radius, 10);
        verify(clean.kb.accent === undefined);
        verify(clean.kb.bogus === undefined);
        verify(clean.bad === undefined);
        verify(clean.broken === undefined);
    }

    function test_fallback_without_styles() {
        compare(M.resolve({}, "kb", "background", "base", "#AABBCC"), "#AABBCC");
        compare(M.resolve(null, "kb", "background", "base", "#AABBCC"), "#AABBCC");
    }

    function test_independent_modules() {
        var styles = { kb: { background: "#112233" }, wifi: { background: "#445566" } };
        compare(M.resolve(styles, "kb", "background", "base", "#000000"), "#112233");
        compare(M.resolve(styles, "wifi", "background", "base", "#000000"), "#445566");
        compare(M.resolve(styles, "bt", "background", "base", "#000000"), "#000000");
    }

    function test_state_precedence() {
        var styles = { kb: { background: "#111111", activeBackground: "#222222", hoverBackground: "#333333" } };
        compare(M.resolve(styles, "kb", "background", "base", "#000000"), "#111111");
        compare(M.resolve(styles, "kb", "background", "hover", "#000000"), "#333333");
        compare(M.resolve(styles, "kb", "background", "active", "#000000"), "#222222");
    }

    function test_state_falls_back_to_base() {
        var styles = { kb: { background: "#111111" } };
        compare(M.resolve(styles, "kb", "background", "active", "#000000"), "#111111");
    }

    function test_radius() {
        var styles = { sysmon: { radius: 12 } };
        compare(M.resolveRadius(styles, "sysmon", 4), 12);
        compare(M.resolveRadius(styles, "kb", 4), 4);
        compare(M.resolveRadius({ kb: { radius: 100 } }, "kb", 4), 4);
    }
}
