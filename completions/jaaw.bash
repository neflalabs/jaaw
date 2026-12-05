# Bash completion for jaaw

_jaaw_get_aliases() {
    local alias_file="${XDG_CONFIG_HOME:-$HOME/.config}/jaaw/aliases.tsv"
    if [ -f "$alias_file" ]; then
        awk -F'\t' '$1 !~ /^#/ && NF {print $1}' "$alias_file" 2>/dev/null
    fi
}

# ADB subcommands offered after: jaaw exec <alias> <TAB>
_JAAW_ADB_CMDS="devices connect disconnect pair shell emu logcat install install-multiple uninstall push pull sync bugreport jdwp forward reverse mdns ppp tcpip usb kill-server start-server reconnect wait-for-device get-state get-serialno get-devpath remount reboot reboot-bootloader sideload root unroot disable-verity enable-verity backup restore screenshot screenrecord"

_jaaw_completions() {
    local cur prev subcmds opts
    COMPREPLY=()
    cur="${COMP_WORDS[COMP_CWORD]}"
    prev="${COMP_WORDS[COMP_CWORD-1]}"

    subcmds="alias devices exec shell scrcpy use init update"
    opts="-w --wizard -p --pair -c --connect -s --screen -b --bitrate --screen-off --off --scrcpy-args -u --usb -m --manual -l --list -d --diag -r --reset -t --timeout -U --update -v --version -h --help"

    case "$prev" in
        -t|--timeout)
            mapfile -t COMPREPLY < <(compgen -W "10 30 60 120" -- "$cur")
            return 0
            ;;
        -b|--bitrate)
            mapfile -t COMPREPLY < <(compgen -W "1M 2M 4M 6M 8M 12M 16M" -- "$cur")
            return 0
            ;;
        --scrcpy-args)
            return 0
            ;;
        init)
            mapfile -t COMPREPLY < <(compgen -W "bash zsh fish" -- "$cur")
            return 0
            ;;
        alias)
            mapfile -t COMPREPLY < <(compgen -W "set list rm get" -- "$cur")
            return 0
            ;;
        shell|scrcpy|use|exec)
            local aliases
            aliases=$(_jaaw_get_aliases)
            mapfile -t COMPREPLY < <(compgen -W "$aliases" -- "$cur")
            return 0
            ;;
    esac

    if [ "$COMP_CWORD" -ge 2 ]; then
        local first="${COMP_WORDS[1]}"
        if [ "$first" = "exec" ] && [ "$COMP_CWORD" -ge 3 ]; then
            # jaaw exec <alias> <adb-command> [adb-args...]
            if [ "$COMP_CWORD" -eq 3 ]; then
                # Posisi ke-3: tawarkan ADB subcommand
                mapfile -t COMPREPLY < <(compgen -W "$_JAAW_ADB_CMDS" -- "$cur")
                return 0
            else
                # Posisi ke-4+: argumen spesifik tiap adb subcommand
                local adb_sub="${COMP_WORDS[3]}"
                case "$adb_sub" in
                    shell)
                        if [ "$COMP_CWORD" -eq 4 ]; then
                            local shell_cmds="ls cat rm mkdir cp mv chmod chown id ps top df du mount umount am pm settings getprop setprop dumpsys input swipe tap wm date echo grep find"
                            mapfile -t COMPREPLY < <(compgen -W "$shell_cmds" -- "$cur")
                        fi
                        ;;
                    install|install-multiple)
                        mapfile -t COMPREPLY < <(compgen -f -X '!*.apk' -- "$cur")
                        ;;
                    push)
                        mapfile -t COMPREPLY < <(compgen -f -- "$cur")
                        ;;
                    logcat)
                        if [[ "$cur" == -* ]]; then
                            mapfile -t COMPREPLY < <(compgen -W "-v -b -c -d -f -g -n -r -s -t" -- "$cur")
                        fi
                        ;;
                esac
                return 0
            fi
        fi
        if [ "$first" = "alias" ]; then
            case "$prev" in
                rm|del|delete|get)
                    local aliases
                    aliases=$(_jaaw_get_aliases)
                    mapfile -t COMPREPLY < <(compgen -W "$aliases" -- "$cur")
                    return 0
                    ;;
            esac
        fi
    fi

    if [[ "$cur" == -* ]]; then
        mapfile -t COMPREPLY < <(compgen -W "$opts" -- "$cur")
        return 0
    else
        mapfile -t COMPREPLY < <(compgen -W "$subcmds $opts" -- "$cur")
        return 0
    fi
}

complete -F _jaaw_completions jaaw
