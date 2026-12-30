[doc("List the available development and acceptance commands.")]
[private]
default:
    @just --list

[doc("Restore the Pandoc checkout, Neovim integration and Zettlr-Pandoc desktop profile.")]
[private]
restore-authoring:
    bash bin/restore-authoring

[doc("Check staged source syntax using the installed shared checker.")]
[private]
test-commit:
    @ai-review-ci local-check --scope staged

[doc("Check outgoing source syntax using the installed shared checker.")]
[private]
test-push:
    @ai-review-ci local-check --scope push

[doc("Prepare locked AGS dependencies explicitly.")]
[private]
test-prepare:
    just -f stow/ags/.config/ags/control-panel/Justfile test-prepare

[doc("Run one repository test. Control-panel paths may also be relative to the package.")]
test-file file case="":
    #!/usr/bin/env bash
    set -euo pipefail
    case {{quote(file)}} in
        tests/*.mjs) ai-test-focus --runner node-script --file {{quote(file)}} {{if case == "" { "" } else { "--case " + quote(case) }}} ;;
        *.py) just test-py {{quote(file)}} {{quote(case)}} ;;
        *) just -f stow/ags/.config/ags/control-panel/Justfile test-file {{quote(trim_start_match(file, "stow/ags/.config/ags/control-panel/"))}} {{quote(case)}} ;;
    esac

[doc("Verify the latest completed import from an open durable Work tab.")]
check-work-import:
    #!/usr/bin/env bash
    set -euo pipefail
    journalctl --user -u memory-work.service -I --grep '^Work coverage ' -o cat \
        | sed -n 's/^Work coverage //p' \
        | jq -e '., (.failed == 0 and .listed == (.fetched + .cached + .empty))'
    test "$(systemctl --user show -P ActiveState memory-work.service)" = inactive
    test "$(systemctl --user show -P Result memory-work.service)" = success

[doc("Check formatting of one control-panel TypeScript source file, relative to that package.")]
check-file file:
    just -f stow/ags/.config/ags/control-panel/Justfile check-file {{quote(file)}}

[doc("Run one Python test file under tests/ or one pytest node suffix.")]
test-py file case="":
    @ai-test-focus --runner pytest --python python3 --file {{quote(file)}} {{if case == "" { "" } else { "--case " + quote(case) }}}

[doc("Run repository integrity and Python acceptance checks.")]
[private]
test:
    #!/usr/bin/env bash
    set -euo pipefail
    cd "{{justfile_directory()}}"
    if git submodule status --recursive 2>/dev/null | grep -q '^-'; then
        echo "Error: uninitialized submodule(s) — run 'git submodule update --init --recursive':" >&2
        git submodule status --recursive | grep '^-' >&2
        exit 1
    fi
    echo "dotfiles: submodules OK"
    python3 -m unittest discover -s tests -v

[doc("Run repository acceptance and all AGS native tests and CI diagnostics.")]
[private]
test-ci: test
    just -f stow/ags/.config/ags/justfile test-ci
