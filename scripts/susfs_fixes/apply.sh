PATCH_CONTEXT_FIX=""
case "$KERNEL_VERSION" in
  6.6|6.12)
    PATCH_CONTEXT_FIX=loop
    ;;
esac
if [[ -n "$PATCH_CONTEXT_FIX" ]]; then
  PATCH_CONTEXT_FIX="$PATCH_CONTEXT_FIX" perl -0777 -i -pe '
    my $fix = $ENV{PATCH_CONTEXT_FIX};
    my $file = $fix eq "stat" ? "fs/stat.c" : "scripts/kallsyms.c";
    my @sections = split /(?=^diff --git )/m;
    my $original = $_;
    for my $section (@sections) {
      next unless $section =~ m{\Adiff --git a/\Q$file\E b/\Q$file\E\n};
      if ($fix eq "loop") {
        $section =~ s/^\+\t\tfor \(p = ksu_susfs_prefixes; \*p; p\+\+\)\n/+\t\tfor (const char * const *p = ksu_susfs_prefixes; *p; p++)\n/gm;
        next;
      }
      my @hunks = split /(?=^@@ )/m, $section;
      for my $hunk (@hunks) {
        next unless $hunk =~ /\A@@ /;
        my $delta = 0;
        if ($fix eq "stat") {
          my $guard = " \tif (error)\n \t\tgoto out_path;\n";
          if (index($hunk, $guard) < 0 && $hunk =~ s/^( \terror = vfs_getattr\(&path, stat, request_mask, flags\);\n)/$1$guard/m) {
            $delta = 2;
          }
        } elsif ($hunk =~ s/^ \t\t\t\{"lto-clang",       no_argument, &lto_clang,       1\},\n//m) {
          $delta = -1;
        } elsif ($hunk =~ /^\+static int ksu_susfs_symbol_hide;/m) {
          $hunk =~ s/ \[--lto-clang\]//g;
        }

        $hunk =~ s/\A(@@ -\d+,)(\d+)( \+\d+,)(\d+)( @@)/$1.($2+$delta).$3.($4+$delta).$5/e if $delta;
      }
      $section = join "", @hunks;
    }
    $_ = join "", @sections;
    print STDERR "已适配 SUSFS 的 stat 或 kallsyms 补丁上下文\n" if $_ ne $original;
  ' "$SUSFS_PATCH"
fi
patch -p1 < "$SUSFS_PATCH" || true
