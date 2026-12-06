// Puts the game's icon and version info into a Windows export template, the
// job Godot 4.4's "Modify Resources" export option hands to rcedit (a Windows
// program). Used to build the Windows exe on Linux, where rcedit can't run
// without Wine. Patch the TEMPLATE, then export with it: Godot appends the .pck
// to the exe after this step, so don't run this on an exported exe.
//
//   npm install resedit@2.0.3
//   node patch_exe_resources.js <windows_release_x86_64.exe> <art/icon/icon.ico> <out.exe> 0.7.0.0 "it's warm down here"
//
// Then put out.exe where Godot looks for the release template (or point the
// preset's custom_template/release at it), untick "Modify Resources" for that
// export, and export as usual.
const fs = require('fs');
const R = require('resedit');
const [src, ico, out, ver, name] = process.argv.slice(2);
if (!name) {
	console.error('usage: node patch_exe_resources.js <template.exe> <icon.ico> <out.exe> <a.b.c.d> <name>');
	process.exit(1);
}
const exe = R.NtExecutable.from(fs.readFileSync(src), {ignoreCert: true});
const res = R.NtExecutableResource.from(exe);
// The template's icon group is GODOT_ICON (it's what the window uses too).
const icon = R.Data.IconFile.from(fs.readFileSync(ico));
R.Resource.IconGroupEntry.replaceIconsForResource(res.entries, 'GODOT_ICON', 1033, icon.icons.map(i => i.data));
// The same fields Godot's rcedit call sets; company and copyright are left as
// the template has them, as Godot does when the preset leaves them empty.
const vi = R.Resource.VersionInfo.fromEntries(res.entries)[0];
const v = ver.split('.').map(Number);
vi.setFileVersion(v[0], v[1], v[2], v[3], 1033);
vi.setProductVersion(v[0], v[1], v[2], v[3], 1033);
vi.setStringValues({lang: 1033, codepage: 1200},
		{FileVersion: ver, ProductVersion: ver, ProductName: name, FileDescription: name});
vi.outputToResourceEntries(res.entries);
res.outputResource(exe);
fs.writeFileSync(out, Buffer.from(exe.generate()));
console.log('icon sizes:', icon.icons.map(i => (i.width || 256) + 'px').join(' '), '->', out);
