# Project Format

Projects use a package directory:

- `MySong.dawproj/project.json`
- `MySong.dawproj/media/*`
- `MySong.dawproj/plugins/*`
- `MySong.dawproj/cache/*`

## Schema

- Schema file: `schemas/project-v1.schema.json`
- Root object includes `format_version` (const `1`) for migration safety.

## Migration strategy

- Every project loader must branch on `format_version`.
- Introduce explicit migrators (`v1 -> v2`) rather than in-place mutation.
- Preserve unknown fields where possible for forward compatibility.
