#!/usr/bin/env ruby

COMPONENT = ARGV[0]
VERSION   = ARGV[1]

abort("Usage: #{$PROGRAM_NAME} <component-name> <version>") unless COMPONENT && VERSION

REPO_DIR = "asa-atmis-ocp-deploy"

abort("Directory '#{REPO_DIR}' not found") unless Dir.exist?(REPO_DIR)

puts "Component : #{COMPONENT}"
puts "Version   : #{VERSION}"
puts

#
# 1. Update image-tag in pipeline run YAML
#    (preserves original formatting/indentation/comments)
#
pipeline_pattern = File.join(
  REPO_DIR,
  "deployments/base/atmis/4-atmis-pipelines/pipeline-build-bn/pipelineruns",
  "*#{COMPONENT}*.yaml"
)

pipeline_files = Dir.glob(pipeline_pattern)

abort("No pipeline YAML found matching component '#{COMPONENT}'") if pipeline_files.empty?

pipeline_files.each do |file|
  puts "Updating image-tag in #{file}"

  content = File.read(file)

  found = false

  updated = content.gsub(
    /^(\s*-\s*name:\s*image-tag\s*\R\s*value:\s*).*$/
  ) do
    found = true
    "#{$1}#{VERSION}"
  end

  unless found
    warn "  Skipping: image-tag parameter not found"
    next
  end

  File.write(file, updated)

  puts "  image-tag updated -> #{VERSION}"
end

puts

#
# 2. Update app.kubernetes.io/version in 2-deployment.yaml
#    (preserves original formatting)
#
deployment_pattern = File.join(
  REPO_DIR,
  "deployments/base/atmis/5-atmis-apps",
  "*#{COMPONENT}*",
  "2-deployment.yaml"
)

deployment_files = Dir.glob(deployment_pattern)

if deployment_files.empty?
  warn "No deployment files found for component '#{COMPONENT}'"
else
  deployment_files.each do |file|
    puts "Updating app.kubernetes.io/version in #{file}"

    content = File.read(file)

    updated = content.gsub(
      /^(\s*app\.kubernetes\.io\/version:\s*).*$/,
      "\\1#{VERSION}"
    )

    File.write(file, updated)
  end
end

puts

#
# 3. Update image tag in overlay kustomization.yaml
#    Only under overlay directories containing -tst- or -prd-
#    (preserves original formatting)
#
kustomization_files =
  Dir.glob(
    File.join(
      REPO_DIR,
      "deployments/overlay/*-tst-*/atmis-apps/*#{COMPONENT}*/kustomization.yaml"
    )
  ) +
  Dir.glob(
    File.join(
      REPO_DIR,
      "deployments/overlay/*-prd-*/atmis-apps/*#{COMPONENT}*/kustomization.yaml"
    )
  )

if kustomization_files.empty?
  warn "No kustomization.yaml files found for component '#{COMPONENT}'"
else
  kustomization_files.each do |file|
    puts "Updating image tag in #{file}"

    content = File.read(file)

    updated = content.gsub(
      /^(\s*value:\s*.+:)([^:\s]+)\s*$/
    ) do
      "#{$1}#{VERSION}"
    end

    File.write(file, updated)
  end
end

puts
puts "Completed."