#!/usr/bin/perl
# Prints "<count> <fingerprint>" for every synced script under src/ except Shared/BuildInfo: each script's
# "Prefix/Path=Class=hash" line (the hash Studio's tools/StudioCheck.luau and tools/SyncStudio.luau use: CR and
# trailing newlines removed, x = (x * 31 + byte) % 1000000007), sorted, joined with newlines and hashed the same way.
# Used by tools/Stamp.sh; the Studio side must give the same two numbers.
use strict;
use warnings;
use File::Find;

sub h {
	my ($s) = @_;
	$s =~ s/\r//g;
	$s =~ s/\n+\z//;
	my $x = 0;
	$x = ($x * 31 + $_) % 1000000007 for unpack("C*", $s);
	return $x;
}

my @lines;
for my $root (qw(Server Client Shared)) {
	find({ no_chdir => 1, wanted => sub {
		return unless -f $_ && /\.luau\z/;
		(my $rel = $_) =~ s{\Asrc/\Q$root\E/}{};
		return if $root eq 'Shared' && $rel eq 'BuildInfo.luau';
		return if $rel =~ m{\A(?:StudioTestRun|StudioNativeCheck)\.luau\z};
		my ($name, $class);
		if ($rel =~ /\A(.*)\.server\.luau\z/) { ($name, $class) = ($1, 'Script') }
		elsif ($rel =~ /\A(.*)\.local\.luau\z/) { ($name, $class) = ($1, 'LocalScript') }
		else { ($name = $rel) =~ s/\.luau\z//; $class = 'ModuleScript' }
		open(my $fh, '<:raw', $_) or die "$_: $!";
		local $/;
		my $src = <$fh>;
		push @lines, "$root/$name=$class=" . h($src);
	} }, "src/$root");
}
@lines = sort @lines;
print scalar(@lines), " ", h(join("\n", @lines)), "\n";
