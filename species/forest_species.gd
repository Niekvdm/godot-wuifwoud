# Copyright (c) 2026 Digitzone
# SPDX-License-Identifier: MIT
@tool
class_name ForestSpecies
extends Resource
## One species of a Wuifwoud pack: what the forest needs to grow it, its id (the name the flora
## profiles, the forest types and trees.json use), kind, crown, trunk, age flags and alpha cut, its mesh and its bark and
## foliage textures. Files are PATHS, not resource dependencies: a pack whose meshes are missing (a project that keeps
## licensed meshes out of version control) still loads, and each such species is said once and not drawn.

## A species no pack names a radius for gets this trunk (m).
const DEFAULT_TRUNK_RADIUS := 0.26
## The alpha cut a species names none for.
const DEFAULT_ALPHA_CUT := 0.5

## Unique across the packs a project grows (the first resolved pack wins a clash).
@export var id := ""
## The name a library shows.
@export var display_name := ""
## A bush has no impostor card, a short dissolve, and casts no shadow.
@export_enum("tree", "bush") var kind := "tree"
## The family of the procedural card silhouette.
@export_enum("broadleaf", "conifer", "palm") var crown := "broadleaf"
## The trunk collider's radius; 0: none.
@export_range(0.0, 3.0, 0.01, "suffix:m") var trunk_radius := DEFAULT_TRUNK_RADIUS
## The age subsets: a forest map's old growth takes the mature species of a pool, young growth the young ones.
@export var mature := false
## Young growth takes it (see mature).
@export var young := false
## The foliage's alpha cutoff.
@export_range(0.0, 1.0, 0.01) var alpha_cut := DEFAULT_ALPHA_CUT
## An imported scene: its `<name>_LOD0..3` nodes are the authored LOD chain (else its largest mesh, and a generated
## chain); a node named like a collider is never taken.
@export_file("*.gltf", "*.glb", "*.fbx", "*.FBX", "*.blend", "*.tscn", "*.scn") var mesh := ""
## The material names of its leaf surfaces; empty: the name rule (bark, trunk, wood are bark; leaf, leaves, needle,
## vegetation, cutout are foliage; a surface with no material is foliage past the first).
@export var foliage_materials := PackedStringArray()

## The bark's colour.
@export_group("Bark")
@export_file("*.png", "*.jpg", "*.jpeg", "*.tga", "*.webp", "*.exr", "*.dds", "*.ktx") var bark_albedo := ""
## The bark's normal map.
@export_file("*.png", "*.jpg", "*.jpeg", "*.tga", "*.webp", "*.exr", "*.dds", "*.ktx") var bark_normal := ""
## Metallic, AO and gloss packed: the forest's mtao map.
@export_file("*.png", "*.jpg", "*.jpeg", "*.tga", "*.webp", "*.exr", "*.dds", "*.ktx") var bark_mtao := ""

## The leaves' colour.
@export_group("Foliage")
@export_file("*.png", "*.jpg", "*.jpeg", "*.tga", "*.webp", "*.exr", "*.dds", "*.ktx") var foliage_albedo := ""
## The leaves' normal map.
@export_file("*.png", "*.jpg", "*.jpeg", "*.tga", "*.webp", "*.exr", "*.dds", "*.ktx") var foliage_normal := ""
## Metallic, AO and gloss packed: the forest's mtao map.
@export_file("*.png", "*.jpg", "*.jpeg", "*.tga", "*.webp", "*.exr", "*.dds", "*.ktx") var foliage_mtao := ""
## Multiplies the foliage's albedo, in linear light (1: the texture as authored). For a pack whose leaves are authored
## darker than leaves are: green leaves reflect about 0.10-0.12 of the light (luminance), needles and dark evergreens
## 0.06-0.08, and leaf textures with shading baked in often read well under that, which renders their shaded side
## near-black. Read by the mesh material, the impostor bake and the picture alike, so a change rebuilds the species.
@export_range(0.25, 4.0, 0.01) var foliage_albedo_scale := 1.0


## A path as stored (res://, or the uid:// the inspector writes) as a res:// path; "" for a uid nothing has.
static func resolve(path: String) -> String:
	if not path.begins_with("uid://"):
		return path
	var uid := ResourceUID.text_to_id(path)
	return ResourceUID.get_id_path(uid) if uid != ResourceUID.INVALID_ID and ResourceUID.has_id(uid) else ""


## The files the pack's build hashes: the mesh (and a glTF's buffer files) and every texture, resolved; the empty ones
## left out.
func files() -> PackedStringArray:
	var out := PackedStringArray()
	for p in [mesh, bark_albedo, bark_normal, bark_mtao, foliage_albedo, foliage_normal, foliage_mtao]:
		var f := resolve(String(p))
		if f != "":
			out.append(f)
			if f.get_extension().to_lower() == "gltf":
				out.append_array(gltf_buffers(f))
	return out


## A .gltf's external buffer files, beside it; none for an embedded (data:) buffer or a file that does not read.
static func gltf_buffers(path: String) -> PackedStringArray:
	var out := PackedStringArray()
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if not (j is Dictionary):
		return out
	for b in (j as Dictionary).get("buffers", []):
		var uri := String(b.get("uri", "")) if b is Dictionary else ""
		if uri != "" and not uri.begins_with("data:"):
			out.append(path.get_base_dir().path_join(uri.uri_decode()))
	return out


## What else a build's output depends on, as built.json keeps it: "settings", an MD5 of the fields the preparation and
## the bake read (its leaf materials, its alpha cut); "roles", an MD5 of which file plays which part (the mesh, the bark's
## and the foliage's textures: the same files in other roles hash the same bytes, but bake differently); and "imports",
## each file's import settings: an MD5 of the [params] of its .import ("" without one), not of its remap, which moves
## with the platform and the engine, and, when those settings name an import script, of that script's source and the
## scripts it extends by path (a changed post-import changes the mesh without touching the file or its settings).
## The fields the preparation and the bake read. foliage_albedo_scale only when it is not 1, so a species built before it
## existed (or left at 1) keeps its settings MD5 and is not rebuilt for nothing.
func _settings_record() -> Dictionary:
	var rec := {"foliage_materials": Array(foliage_materials), "alpha_cut": alpha_cut}
	if not is_equal_approx(foliage_albedo_scale, 1.0):
		rec["foliage_albedo_scale"] = snappedf(foliage_albedo_scale, 0.001)
	return rec


func build_inputs() -> Dictionary:
	var imports := {}
	for f in files():
		imports[f] = import_digest(f)
	return {
		"settings": JSON.stringify(_settings_record(), "", true).md5_text(),
		"roles": roles_digest(),
		"imports": imports,
	}


## Which file plays which part, as an MD5 (the paths resolved).
func roles_digest() -> String:
	var roles := {}
	for k in ["mesh", "bark_albedo", "bark_normal", "bark_mtao", "foliage_albedo", "foliage_normal", "foliage_mtao"]:
		roles[k] = resolve(String(get(k)))
	return JSON.stringify(roles, "", true).md5_text()


## `path`'s import settings as an MD5 ("" without a .import): its [params], and the source of the import script they
## name (and of the scripts that one extends by path) when they name one. Without a script, the MD5 of the [params]
## alone, as before the script was taken in.
static func import_digest(path: String) -> String:
	var params := import_params(path)
	if params == "":
		return ""
	var m := RegEx.create_from_string("import_script/path=\"([^\"]+)\"").search(params)
	if m == null:
		return params.md5_text()
	return (params + "\n" + _script_chain(resolve(m.get_string(1)))).md5_text()


## The sources of a script and of the scripts it extends by path (`extends "<path>"`), up to 8 deep; a script that
## does not read is its path alone.
static func _script_chain(path: String) -> String:
	var out := ""
	var seen := {}
	var at := path
	while at != "" and not seen.has(at) and seen.size() < 8:
		seen[at] = true
		if not FileAccess.file_exists(at):
			out += "\n" + at
			break
		var src := FileAccess.get_file_as_string(at)
		out += "\n" + at + "\n" + src
		var e := RegEx.create_from_string("(?m)^extends\\s+\"([^\"]+)\"").search(src)
		at = resolve(e.get_string(1)) if e != null else ""
	return out


## The [params] section of `path`'s .import ("" without one).
static func import_params(path: String) -> String:
	var imp := path + ".import"
	if not FileAccess.file_exists(imp):
		return ""
	var text := FileAccess.get_file_as_string(imp)
	var at := text.find("\n[params]")
	return text.substr(at).strip_edges() if at >= 0 else ""
