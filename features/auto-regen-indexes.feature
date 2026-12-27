# Report card: the public indexes rebuild on GitHub
# Implementation: bin/wiki-index.py, bin/_wiki_index_bundled.py, bin/gen-skill-indexes.py,
#                 .github/workflows/auto-regen.yml, hooks/pre-commit
# Test: tests/test-index-rebuild.sh
# Session: features/auto-regen-indexes.session.md

Feature: The index files rebuild the same way on this Mac and on GitHub

  @sim-verified
  Scenario: GitHub can rebuild the wiki index without the private convey repo
    Given a fresh clone on a machine with no ~/work/convey
    When python3 bin/wiki-index.py runs
    Then it uses bin/_wiki_index_bundled.py and writes wiki/INDEX.md

  @sim-verified
  Scenario: the bundled copy never goes stale
    Given ~/work/convey/bin/wiki-index.py has changed
    When the pre-commit hook runs bin/wiki-index.py
    Then the bundled copy is refreshed and staged with the commit

  @sim-verified
  Scenario: the Mac and GitHub agree
    Given untracked tools, private pages and links that only resolve on this Mac
    When both rebuild the indexes
    Then the files are identical, because only files git tracks are listed
