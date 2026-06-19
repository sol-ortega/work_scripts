#!/usr/bin/env ruby

require 'rexml/document'
include REXML

COMPONENT = ARGV[0]
BRANCH_NAME = ARGV[1]

abort("Usage: #{$PROGRAM_NAME} <component-name> <branch-name>") unless COMPONENT && BRANCH_NAME

dir = Dir.glob("*-#{COMPONENT}").find { |d| File.directory?(d) }

abort("No directory matching *-#{COMPONENT} found") unless dir

puts "Using directory: #{dir}"

def run!(cmd)
  puts ">> #{cmd}"
  system(cmd) || abort("Command failed: #{cmd}")
end

Dir.chdir(dir) do
  #
  # Git setup
  #
  run!("git checkout develop")
  run!("git pull")

  branch_name = BRANCH_NAME

  branch_exists = system("git show-ref --verify --quiet refs/heads/#{branch_name}")

  if branch_exists
    run!("git checkout #{branch_name}")
  else
    run!("git checkout -b #{branch_name}")
  end

  #
  # Parse pom.xml (STRICT /project/version only)
  #
  pom_file = "pom.xml"
  abort("pom.xml not found") unless File.exist?(pom_file)

  original_xml = File.read(pom_file)
  xml = Document.new(original_xml)

  version_elem = xml.elements["/project/version"]
  abort("Could not find /project/version in pom.xml") unless version_elem

  old_version = version_elem.text.strip

  major, minor, patch = old_version.split(".").map(&:to_i)

  patch += 1
  if patch >= 10
    patch = 0
    minor += 1
  end

  new_version = "#{major}.#{minor}.#{patch}"

  puts "Project version: #{old_version} -> #{new_version}"

  #
  # Replace ONLY /project/version text in raw XML (preserves formatting)
  #
  version_xpath_regex =
    /(<project[^>]*>.*?<version>)(\s*#{Regexp.escape(old_version)}\s*)(<\/version>)/m

  updated_xml = original_xml.gsub(version_xpath_regex) do
    "#{$1}#{new_version}#{$3}"
  end

  #
  # Update common.version (safe DOM edit, rare line so acceptable)
  #
  common_elem = xml.elements["/project/properties/common.version"]

  if common_elem
    updated_xml.sub!(
      /(<common\.version>\s*)(.*?)(\s*<\/common\.version>)/m
    ) do
      "#{$1}1.1.4#{$3}"
    end
    puts "Updated common.version -> 1.1.4"
  else
    warn "Warning: /project/properties/common.version not found"
  end

  File.write(pom_file, updated_xml)

  #
  # Update README.md
  #
  readme_file = "README.md"

  if File.exist?(readme_file)
    content = File.read(readme_file)

    occurrences = content.scan(old_version).size
    content.gsub!(old_version, new_version)

    File.write(readme_file, content)

    puts "Updated README.md (#{occurrences} occurrence(s))"
  else
    warn "Warning: README.md not found"
  end

  puts "\nDone."
  puts "Branch: #{branch_name}"
end