#!/usr/bin/env ruby
# Script to add missing Swift files to Xcode project

require 'securerandom'

project_path = "#{Dir.pwd}/Flowpoke/FlowPoke.xcodeproj/project.pbxproj"
content = File.read(project_path)

# Generate unique IDs (24 hex characters like Xcode uses)
def gen_id
  SecureRandom.hex(12).upcase
end

# Files to add with their groups
files_to_add = {
  'Views' => ['DashboardView.swift', 'SimpleMenuBarView.swift', 'FlowLayout.swift'],
  'Infrastructure' => ['FloatingPanel.swift', 'AlertOverlayPanel.swift'],
  'Services' => ['ProfileDetector.swift']
}

# Generate IDs for new files
file_refs = {}
build_files = {}
group_id = nil

files_to_add.each do |group, files|
  files.each do |file|
    file_refs[file] = gen_id
    build_files[file] = gen_id
  end
end

# Infrastructure group needs to be created
infra_group_id = gen_id

# Add file references
file_ref_section = "/* End PBXFileReference section */"
new_file_refs = files_to_add.flat_map do |group, files|
  files.map do |file|
    "\t\t#{file_refs[file]} /* #{file} */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = #{file}; sourceTree = \"<group>\"; };"
  end
end.join("\n")

content = content.gsub(file_ref_section, new_file_refs + "\n" + file_ref_section)

# Add build files
build_file_section = "/* End PBXBuildFile section */"
new_build_files = files_to_add.flat_map do |group, files|
  files.map do |file|
    "\t\t#{build_files[file]} /* #{file} in Sources */ = {isa = PBXBuildFile; fileRef = #{file_refs[file]} /* #{file} */; };"
  end
end.join("\n")

content = content.gsub(build_file_section, new_build_files + "\n" + build_file_section)

# Add Infrastructure group after Themes group
themes_group_end = /6368A33E2EE7540F00F5D22B \/\* Views \*\/,/
infra_group_def = <<-GROUP
\t\t#{infra_group_id} /* Infrastructure */ = {
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
\t\t\t\t#{file_refs['FloatingPanel.swift']} /* FloatingPanel.swift */,
\t\t\t\t#{file_refs['AlertOverlayPanel.swift']} /* AlertOverlayPanel.swift */,
\t\t\t);
\t\t\tpath = Infrastructure;
\t\t\tsourceTree = "<group>";
\t\t};
GROUP

# Add Infrastructure group to main group children
main_group_children = /634D46CC2EE73E8C003ED54A = \{[\s\S]*?children = \(/
content = content.gsub(main_group_children) do |match|
  match + "\n\t\t\t\t#{infra_group_id} /* Infrastructure */,"
end

# Insert Infrastructure group definition before PBXGroup section end
pbxgroup_end = "/* End PBXGroup section */"
content = content.gsub(pbxgroup_end, infra_group_def + pbxgroup_end)

# Add new Views files to Views group
views_group = /6368A33E2EE7540F00F5D22B \/\* Views \*\/ = \{[\s\S]*?children = \(/
content = content.gsub(views_group) do |match|
  match + "\n\t\t\t\t#{file_refs['DashboardView.swift']} /* DashboardView.swift */," +
         "\n\t\t\t\t#{file_refs['SimpleMenuBarView.swift']} /* SimpleMenuBarView.swift */," +
         "\n\t\t\t\t#{file_refs['FlowLayout.swift']} /* FlowLayout.swift */,"
end

# Add ProfileDetector to Services group
services_group = /6368A3382EE7540F00F5D22B \/\* Services \*\/ = \{[\s\S]*?children = \(/
content = content.gsub(services_group) do |match|
  match + "\n\t\t\t\t#{file_refs['ProfileDetector.swift']} /* ProfileDetector.swift */,"
end

# Add to Sources build phase
sources_phase = /634D46D12EE73E8C003ED54A \/\* Sources \*\/ = \{[\s\S]*?files = \(/
all_build_file_refs = files_to_add.flat_map do |group, files|
  files.map { |f| "\n\t\t\t\t#{build_files[f]} /* #{f} in Sources */," }
end.join("")

content = content.gsub(sources_phase) do |match|
  match + all_build_file_refs
end

# Write back
File.write(project_path, content)
puts "Updated #{project_path}"
puts "Added files:"
files_to_add.each do |group, files|
  files.each { |f| puts "  - #{group}/#{f}" }
end
