#!/usr/bin/env bash
set -euo pipefail

SOURCE="${1:-}"

if [ -z "${SOURCE}" ]; then
  echo "error: missing source file argument" >&2
  exit 1
fi

if [ ! -f "${SOURCE}" ]; then
  echo "error: missing source file: ${SOURCE}" >&2
  exit 1
fi

perl -CSDA -Mutf8 -e '
use strict;
use warnings;
use open qw(:std :encoding(UTF-8));

my $row = 0;
while (my $line = <STDIN>) {
  $row++;
  chomp $line;
  while ($line =~ /(\S+)/g) {
    my $token = $1;
    my $before = substr($line, 0, $-[0]);
    my $col = length($before) + 1;
    print "$row:$col $token\n";
  }
}
' < "${SOURCE}"
