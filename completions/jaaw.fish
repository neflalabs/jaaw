# Fish completion for jaaw

complete -c jaaw -f

function __jaaw_aliases
    set -l alias_file "$HOME/.config/jaaw/aliases.tsv"
    if test -f "$alias_file"
        awk -F'\t' '$1 !~ /^#/ && NF {printf "%s\t%s (%s)\n", $1, $3, $2}' "$alias_file" 2>/dev/null
    end
end

# Subcommands
complete -c jaaw -n "__fish_use_subcommand" -a "alias" -d "Kelola alias nama perangkat Android"
complete -c jaaw -n "__fish_use_subcommand" -a "devices" -d "Tampilkan tabel perangkat aktif dengan mapping alias"
complete -c jaaw -n "__fish_use_subcommand" -a "exec" -d "Jalankan perintah ADB pada alias target"
complete -c jaaw -n "__fish_use_subcommand" -a "shell" -d "Buka shell ADB interaktif pada alias target"
complete -c jaaw -n "__fish_use_subcommand" -a "scrcpy" -d "Buka mirror screen scrcpy pada alias target"
complete -c jaaw -n "__fish_use_subcommand" -a "use" -d "Pilih perangkat aktif (export ANDROID_SERIAL)"
complete -c jaaw -n "__fish_use_subcommand" -a "init" -d "Inisialisasi wrapper shell fungsi adb transparan"
complete -c jaaw -n "__fish_use_subcommand" -a "update" -d "Periksa dan pasang pembaruan terbaru dari GitHub"

# Subcommand arguments
complete -c jaaw -n "__fish_seen_subcommand_from alias" -a "set list rm get"
complete -c jaaw -n "__fish_seen_subcommand_from alias; and __fish_prev_arg_in rm get" -a "(__jaaw_aliases)"
complete -c jaaw -n "__fish_seen_subcommand_from exec shell scrcpy use" -a "(__jaaw_aliases)"
complete -c jaaw -n "__fish_seen_subcommand_from init" -a "bash zsh fish"

# ADB commands after: jaaw exec <alias> <TAB>
function __jaaw_exec_needs_adb_cmd
    set -l tokens (commandline -poc)
    # tokens[1]=jaaw, tokens[2]=exec, tokens[3]=<alias>, tokens[4]=<adb-cmd?>
    test (count $tokens) -eq 4 -a "$tokens[2]" = exec
end

function __jaaw_exec_shell_subcmd
    set -l tokens (commandline -poc)
    test (count $tokens) -eq 5 -a "$tokens[2]" = exec -a "$tokens[4]" = shell
end

complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "shell\t'Buka shell interaktif di perangkat'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "logcat\t'Tampilkan log perangkat'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "install\t'Install APK ke perangkat'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "install-multiple\t'Install split APK'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "uninstall\t'Hapus aplikasi dari perangkat'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "push\t'Upload file ke perangkat'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "pull\t'Download file dari perangkat'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "sync\t'Sinkronisasi partisi sistem'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "reboot\t'Restart perangkat'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "reboot-bootloader\t'Restart ke bootloader'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "sideload\t'Flash OTA via sideload'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "root\t'Restart adbd sebagai root'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "unroot\t'Restart adbd tanpa root'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "remount\t'Remount partisi /system (r/w)'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "bugreport\t'Ambil laporan bug perangkat'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "screencap\t'Screenshot layar perangkat'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "screenrecord\t'Rekam layar perangkat'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "forward\t'Alihkan port dari host ke perangkat'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "reverse\t'Alihkan port dari perangkat ke host'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "tcpip\t'Restart adbd dalam mode TCP/IP'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "usb\t'Restart adbd dalam mode USB'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "connect\t'Hubungkan ke perangkat via TCP/IP'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "disconnect\t'Putuskan koneksi TCP/IP'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "pair\t'Lakukan pairing ke perangkat'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "wait-for-device\t'Tunggu sampai perangkat ready'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "get-state\t'Tampilkan status perangkat'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "get-serialno\t'Tampilkan nomor seri perangkat'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "get-devpath\t'Tampilkan jalur perangkat'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "kill-server\t'Hentikan ADB server'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "start-server\t'Jalankan ADB server'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "reconnect\t'Reconnect ke perangkat'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "jdwp\t'Tampilkan PID proses yang dapat di-debug'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "backup\t'Backup data perangkat'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "restore\t'Restore backup perangkat'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "emu\t'Kirim perintah ke emulator'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "mdns\t'Kelola mDNS discovery'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "disable-verity\t'Matikan dm-verity'"
complete -c jaaw -n "__jaaw_exec_needs_adb_cmd" -f -a "enable-verity\t'Aktifkan dm-verity'"

# Android shell commands after: jaaw exec <alias> shell <TAB>
complete -c jaaw -n "__jaaw_exec_shell_subcmd" -f -a "ls\t'Daftar file'"
complete -c jaaw -n "__jaaw_exec_shell_subcmd" -f -a "cat\t'Tampilkan isi file'"
complete -c jaaw -n "__jaaw_exec_shell_subcmd" -f -a "rm\t'Hapus file'"
complete -c jaaw -n "__jaaw_exec_shell_subcmd" -f -a "mkdir\t'Buat direktori'"
complete -c jaaw -n "__jaaw_exec_shell_subcmd" -f -a "cp\t'Salin file'"
complete -c jaaw -n "__jaaw_exec_shell_subcmd" -f -a "mv\t'Pindahkan file'"
complete -c jaaw -n "__jaaw_exec_shell_subcmd" -f -a "am\t'Activity Manager'"
complete -c jaaw -n "__jaaw_exec_shell_subcmd" -f -a "pm\t'Package Manager'"
complete -c jaaw -n "__jaaw_exec_shell_subcmd" -f -a "settings\t'Baca/tulis sistem settings'"
complete -c jaaw -n "__jaaw_exec_shell_subcmd" -f -a "getprop\t'Baca properti sistem'"
complete -c jaaw -n "__jaaw_exec_shell_subcmd" -f -a "setprop\t'Tulis properti sistem'"
complete -c jaaw -n "__jaaw_exec_shell_subcmd" -f -a "dumpsys\t'Dump info layanan sistem'"
complete -c jaaw -n "__jaaw_exec_shell_subcmd" -f -a "input\t'Simulasi input'"
complete -c jaaw -n "__jaaw_exec_shell_subcmd" -f -a "wm\t'Window Manager'"
complete -c jaaw -n "__jaaw_exec_shell_subcmd" -f -a "ps\t'Tampilkan proses berjalan'"
complete -c jaaw -n "__jaaw_exec_shell_subcmd" -f -a "top\t'Monitor penggunaan CPU/RAM'"
complete -c jaaw -n "__jaaw_exec_shell_subcmd" -f -a "df\t'Informasi disk'"
complete -c jaaw -n "__jaaw_exec_shell_subcmd" -f -a "id\t'Tampilkan user/group id'"
complete -c jaaw -n "__jaaw_exec_shell_subcmd" -f -a "find\t'Cari file/direktori'"

# Modes & Actions
complete -c jaaw -s w -l wizard -d "Buka menu wizard TUI interaktif"
complete -c jaaw -s p -l pair -d "Pairing via QR Code dan auto-connect"
complete -c jaaw -s c -l connect -d "Quick-connect ke perangkat aktif di Wi-Fi"
complete -c jaaw -s u -l usb -d "Alihkan perangkat USB ke Wireless ADB port 5555"
complete -c jaaw -s m -l manual -d "Pairing manual dengan 6-digit code & IP:Port"
complete -c jaaw -s l -l list -d "Lihat riwayat perangkat tersimpan"
complete -c jaaw -s d -l diag -d "Jalankan diagnostik sistem & firewall"
complete -c jaaw -s r -l reset -d "Restart ADB server & disconnect perangkat"
complete -c jaaw -s U -l update -d "Periksa dan pasang pembaruan terbaru dari GitHub"

# Mirroring & Streaming
complete -c jaaw -s s -l screen -d "Auto-launch scrcpy mirror screen setelah konek"
complete -c jaaw -s b -l bitrate -x -a "1M 2M 4M 6M 8M 12M 16M" -d "Set custom scrcpy video bitrate"
complete -c jaaw -l screen-off -l off -d "Matikan layar HP saat mirror screen"
complete -c jaaw -l scrcpy-args -x -d "Kirim argumen custom ke scrcpy"

# General Options
complete -c jaaw -s t -l timeout -x -a "10 30 60 120" -d "Set timeout deteksi mDNS (detik)"
complete -c jaaw -s v -l version -d "Tampilkan informasi versi & pembuat"
complete -c jaaw -s h -l help -d "Tampilkan bantuan"
