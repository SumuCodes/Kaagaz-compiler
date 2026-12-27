# Offline Indian state and district data

`india_states_districts.json` is an offline snapshot derived from the
[India Postal Pincode Dataset LGD district index](https://github.com/bilal-webdev/india-postal-pincode-dataset/blob/105d24c80867c8a7121c140add8792165d0b7df5/json/india-district-index.json),
at commit `105d24c80867c8a7121c140add8792165d0b7df5` (MIT license). The JSON
retains the source URL, commit, source-file hash, and retrieval date in its
`source` metadata.

The snapshot contains 36 state/union-territory records and 782 district
records. It adds the Hindi state/union-territory names and stable IDs used by
the app. The source records without an LGD district code were omitted; Mahe
and Yanam are included for Puducherry. District names are displayed in English.

This is a bundled convenience dataset, not a live government service. Its
coverage has not been independently reconciled against the current official
LGD directory. Verify a location with the relevant authority if an entry is
missing or appears outdated; update this snapshot and its source metadata
together.
