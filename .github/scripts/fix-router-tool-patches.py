#!/usr/bin/env python3
"""Refresh luci-app-router-tool patches when the LuCI feed changes.

The package copies LuCI views and patches them. When LuCI migrates those
views, the upstream patch context can become stale; adjust the affected
hunks in place before compilation.
"""

import sys
from pathlib import Path


def fix_itemlist(patch, target):
    if not patch.is_file() or not target.is_file():
        return
    if "ui.itemlist(" not in target.read_text(encoding="utf-8"):
        return
    text = patch.read_text(encoding="utf-8")
    if "L.itemlist(" not in text:
        return
    patch.write_text(text.replace("L.itemlist(", "ui.itemlist("),
                     encoding="utf-8", newline="\n")
    print("router-tool: refreshed %s (ui.itemlist)" % patch.name)


def fix_overview_patch(patch, template):
    if not patch.is_file() or not template.is_file():
        return
    tpl = template.read_text(encoding="utf-8")
    if "\t\tstatusUI = ui;\n\t\tui.instantiateView('status/index');" not in tpl:
        return
    text = patch.read_text(encoding="utf-8")
    if "statusUI = ui;" in text:
        return
    old = (
        "@@ -62,7 +62,7 @@ function renderBadge(icon, title) {\n"
        " \n"
        " <script>\n"
        " \tL.require('ui').then(function(ui) {\n"
        "-\t\tui.instantiateView('status/index');\n"
        "+\t\tui.instantiateView('status/index-router-tool');\n"
        " \t});\n"
        " </script>\n"
    )
    new = (
        "@@ -62,8 +62,8 @@ function renderBadge(icon, title) {\n"
        " \n"
        " <script>\n"
        " \tL.require('ui').then(function(ui) {\n"
        " \t\tstatusUI = ui;\n"
        "-\t\tui.instantiateView('status/index');\n"
        "+\t\tui.instantiateView('status/index-router-tool');\n"
        " \t});\n"
        " </script>\n"
    )
    if old not in text:
        return
    patch.write_text(text.replace(old, new), encoding="utf-8", newline="\n")
    print("router-tool: refreshed %s (statusUI)" % patch.name)


def main():
    if len(sys.argv) != 3:
        print("usage: %s <feeds-path> <patches-dir>" % sys.argv[0], file=sys.stderr)
        return 2

    feeds = Path(sys.argv[1])
    patches = Path(sys.argv[2])
    network = feeds / "luci/modules/luci-mod-network/htdocs/luci-static/resources/view/network"
    status = feeds / "luci/modules/luci-mod-status/ucode/template/admin_status/index.ut"

    fix_itemlist(patches / "002-align-interface-traffic-counters.patch",
                 network / "interfaces.js")
    fix_itemlist(patches / "004-integrate-wireless-settings.patch",
                 network / "wireless.js")
    fix_overview_patch(patches / "003-align-overview-port-traffic-counters.patch",
                       status)
    return 0


if __name__ == "__main__":
    sys.exit(main())
