# Portable Perl builds for v4 development

Perl 5.8.8 is the compatibility target. The supported minimum for the
normal CPAN distribution remains 5.14. The portable tree is experimental.
Use a dedicated process with a complete Perl core installation.

## Build on a modern host

Check out [JSON::PP 4.19](https://github.com/makamaka/JSON-PP/tree/a76d1fd40e5b092da4c880a5edb417e6f8443568)
with LF line endings. From the JQ-Lite checkout run

```sh
perl maint/build-portable.pl /path/to/JSON-PP ../jq-lite-portable
```

The destination must be new. The builder checks SHA-256 for the two
upstream modules before and after copying. It retains the upstream
copyright and license text. Discard a partial directory if the build fails.
Review upstream changes and update the pinned revision and both checksums
together when upgrading JSON::PP. Run the portability tests again.

## Verify on the target

Copy the entire portable directory to a trusted location. Only the build
host needs Digest::SHA. Keep bin and lib together. From the portable directory run

```sh
echo '{"a":[1,2]}' | perl bin/jq-lite -c '[.a[] | . + 1]'
perl -Ilib -MJQ::Lite -e 'print "$JSON::PP::VERSION $INC{q(JSON/PP.pm)}\n"'
perl -Ilib /path/to/JQ-Lite/t/perl_portability.t
```

Expect `[2,3]`, JSON::PP 4.19 from the portable tree and 12 passing tests.
The last command needs the source test file. Avoid putting the portable
directory on a global PERL5LIB or installing its modules into system Perl.
The separate portable tree keeps JSON::PP out of the regular CPAN package.
