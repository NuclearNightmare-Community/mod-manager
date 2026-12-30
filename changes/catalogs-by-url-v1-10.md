### Fixed
- An added catalog that declares the official catalog's tick picture as its icon is no longer drawn with it (byte comparison with `img/tick.png`; a redrawn or re-saved tick is still drawn).
- The changed-key panel shows the new key under the accepted one (read from Nucleus's re-keyed message).
- The single INSTALL or UPDATE confirm of a mod from an added catalog names that catalog; UPDATE ALL's confirm does not.
- On the CATALOGS list and panel a long name of an added catalog is cut at 24 characters, and its owner at 16 (list) and 40 (panel).
  Story: catalogs-by-url-v1 10.
  For players: A catalog you add can no longer use the official catalog's tick picture. When a catalog's key changes you now see both keys, and installing or updating one mod from a catalog you added says which one (UPDATE ALL does not). Long names and owners of catalogs you added are shortened on the CATALOGS tab.
