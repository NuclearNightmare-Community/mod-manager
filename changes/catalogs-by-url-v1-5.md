### Added
- A CATALOGS tab: add a mod catalog by its `https` address, see what it is (name, owner, signing key, address, mod count)
  and accept it, refresh it, or remove it. BROWSE and INSTALLED mark each mod with its catalog and have a CATALOG filter;
  the same mod id in two catalogs is two rows, marked DIFFERENT FILE when the files differ. Installs, updates and
  revocations use the catalog a mod came from. Needs Nucleus 0.58.0.
  Story: catalogs-by-url-v1 5.
  For players: You can now add other people's mod catalogs by address and install their mods. Adding a catalog means
  trusting its owner: mods are programs that run on your computer.

### Fixed
- Catalogs review: an added catalog named "Official" or "No catalog" is shown in quotes; a refused catalog refresh is said in words; icons held back by checking a new catalog are fetched; unit tests for the source-catalog rules.
