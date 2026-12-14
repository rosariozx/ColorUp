-- The group (join) key, encrypted with a key derived from OWNER_VIEW_SECRET, so the
-- owner tools can share the current join link. NULL until set (new groups, a
-- join-link reset, or the owner saving the existing link once).
ALTER TABLE groups ADD COLUMN group_key_sealed TEXT;
