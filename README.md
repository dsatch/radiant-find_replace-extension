# Find and Replace

Finds text across a [Radiant CMS](https://github.com/radiant/radiant) site, and
replaces it in the pages, layouts and snippets you choose. This is
[radiant-find_replace-extension](https://github.com/jomz/radiant-find_replace-extension)
by Benny Degezelle for Radiant on Rails 8, as the gem `radiant_find_replace`. The
old code is in `legacy/`.

    gem "radiant_find_replace", github: "dsatch/radiant-find_replace-extension", branch: "rails8"

It has no tables or settings. Snippets are searched when the snippets extension
is installed.

## Using it

Administrators and designers have "Find/Replace" under Content, at
`/admin/search`:

1. Type the text to find, and tick where to look: page titles, slugs and
   breadcrumbs, and the names and contents of page parts, page fields, layouts
   and snippets.
2. The results list each page, layout and snippet with a match, and where in it.
   Pages marked with ! have a match in their slug, so replacing it changes their
   address and those of the pages below them.
3. Tick the results to change, type the replacement and choose "Replace
   selected". There's no undo, so take a backup before a large replacement.

With "Use regular expressions" these are Ruby's, and the replacement can use what
was matched. For example, find `<p class="title">([^<]*)</p>` and replace it with
`<h2>\1</h2>`.

## Changes from the old extension

* The results say where in each item the matches are, and how many.
* Replacing uses exactly the pattern that found the results. The old one found
  with the database's patterns, where `%` and `_` stood for anything, and
  replaced with Ruby's.
* Without regular expressions, the replacement is put in as typed, `\1` included.
* If one item can't be saved, nothing is replaced, and it says why. The old one
  passed over it without a word.
* The home page's slug is left alone.
* A changed page counts as edited: someone with it open is told so when they save.

## Tests

    bundle install
    bundle exec rake

## Acknowledgements

Benny Degezelle wrote the original. Rails 8 version by Dean Satchell.

## Licence

MIT. See [LICENSE](LICENSE).
