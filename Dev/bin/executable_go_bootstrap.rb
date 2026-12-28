#!/usr/bin/env ruby
# frozen_string_literal: true

require 'erb'
require 'net/http'
require 'optparse'
require 'fileutils'

def main
  options = parse_args

  command = ARGV.shift&.to_s
  project_name = options[:project_name]
  abort 'No command provided. Use go_bootstrap.rb --help for more information' if command.nil? || command.empty?
  abort 'Provide project name with --project_name or -n.' if project_name.nil? || project_name.empty?

  case command
  when 'cli'
    bootstrap_cli_project options
  else
    abort("Unknown command '#{command}'. Use 'go_bootstrap.rb --help' for more information")
  end
end

def parse_args
  options = {
    project_name: '',
    bin_name: '',
    license: '',
    overwrite: false
  }

  OptionParser.new do |opts|
    opts.banner = <<~HELP
      Usage: go_bootstrap.rb [OPTIONS]

      DESCRIPTION:
        This script bootstraps a Go project

      COMMANDS:
        cli: Bootstrap a Go CLI project.

      OPTIONS:
    HELP
    opts.on('-n NAME', '--project-name NAME', 'The name of the project') do |opt|
      options[:project_name] = opt
    end
    opts.on('-b NAME', '--bin-name NAME', 'The name of the binary') do |opt|
      options[:bin_name] = opt
    end
    opts.on('-l LICENSE', '--license LICENSE', 'The License to use.')
    opts.on('-h', '--help', 'Print this help message') do
      puts opts
      exit
    end
  end.parse!(into: options)

  options
end

def bootstrap_cli_project(options)
  project_name = options[:project_name]
  FileUtils.mkdir_p(project_name)

  options[:bin_name] = project_name if options[:bin_name] == ''

  FileUtils.cd(project_name) do
    go_init(project_name)
    write_project_files(options)
    write_license(options[:license], project_name)
    git_init
  end
end

def write_project_files(options)
  tmpl_vars = {
    project_name: options[:project_name],
    bin_name: options[:bin_name],
    license: options[:license].capitalize
  }

  write_templ_file('main.go', MAIN, tmpl_vars)
  write_templ_file('cmd/root.go', ROOT, tmpl_vars)
  write_templ_file('Makefile', MAKEFILE, tmpl_vars)
  write_templ_file('.goreleaser.yml', RELEASER, tmpl_vars)
  write_templ_file('.gitignore', GITIGNORE, tmpl_vars)
  write_templ_file('.github/workflows/release.yml', CI, tmpl_vars)
end

def git_init
  return if Dir.exist?('.git')

  system 'git', 'init'
  system 'git', 'add', '.'
  system 'git', 'commit', '-a', '-m', 'Initial commit by go-bootstrap'
end

def go_init(project_name)
  return if File.exist?('go.mod')

  system 'go', 'mod', 'init', "github.com/kakeetopius/#{project_name}"
end

def go_tidy
  puts 'Pulling dependencies.............'
  successful = system 'go', 'mod', 'tidy'
  puts "Could not pull dependencies. Run 'go mod tidy' later to try again.\n\n" unless successful
end

def write_license(license, project_name)
  return if license.empty?
  return if File.exist?('LICENSE')

  valid_licenses = %w[agpl3 apache2 bsd2 bsd3 cc0 cc_by cc_by_nc cc_by_nc_nd cc_by_nc_sa cc_by_nd cc_by_sa ccdl epl gpl2
                      gpl3 isc lgpl mit mpl unlicense wtfpl x11 zlib]

  abort "Unknown license: '#{license}'" unless valid_licenses.include? license.downcase

  puts 'Getting LICENSE file......'

  license_url = "https://raw.githubusercontent.com/licenses/license-templates/master/templates/#{license.downcase}.txt"

  license, successfull = fetch(license_url)
  unless successfull
    puts 'Could not fetch LICENSE at this moment'
    return
  end
  convert_to_erb!(license)

  license_details = {
    organization: 'Kakeeto Pius',
    year: Time.now.year,
    project: project_name
  }

  write_templ_file('LICENSE', license, license_details)
end

def write_templ_file(out_file, tmpl, vars)
  return if File.exist?(out_file)

  FileUtils.mkdir_p(File.dirname(out_file))

  File.write(out_file, ERB.new(tmpl).result_with_hash(vars))
end

def convert_to_erb!(string)
  string.gsub!('{{', '<%=')
  string.gsub!('}}', '%>')
end

def fetch(uri)
  out = `curl -fsSL #{uri}`
  success = $?.success?

  [out, success]
end

MAIN = <<~GO
  package main

  import (
  	"os"

  	"github.com/kakeetopius/<%= project_name %>/cmd"
  )

  func main() {
  	err := cmd.RootCommand().Execute()
  	if err != nil {

  		os.Exit(1)
  	}
  }
GO

ROOT = <<~GO
  // Package cmd is used for cli parsing
  package cmd

  import (
  	"github.com/spf13/cobra"
  )

  func RootCommand() *cobra.Command {
  	rootCmd := new(cobra.Command{
  		Use: "<%= project_name %>",
		SilenceUsage: true,
  	})

  	return rootCmd
  }
GO

MAKEFILE = <<~MAKE
  .PHONY:clean
  .DEFAULT_GOAL := build

  BINDIR := bin

  build: | $(BINDIR)
  	@go build -o $(BINDIR)/<%= bin_name %>

  install:
  	@go install -ldflags="-s -w"

  clean:
  	@rm -rf $(BINDIR)

  release:
  	@goreleaser release --clean --auto-snapshot

  publish:
  	@goreleaser release --clean

  $(BINDIR):
  	@mkdir -p $@
MAKE

CI = <<~YAML
  name: Release

  on:
    push:
      tags:
        - v*

  permissions:
    contents: write

  jobs:
    goreleaser:
      runs-on: ubuntu-latest
      steps:
        - name: Checkout
          uses: actions/checkout@v7
          with:
            fetch-depth: 0
        - name: Set up Go
          uses: actions/setup-go@v7
          with:
            go-version-file: "go.mod"
        - name: Run GoReleaser
          uses: goreleaser/goreleaser-action@v7
          with:
            args: release --clean
          env:
            GITHUB_TOKEN: ${{ secrets.GITHUB_TOKEN }}
YAML

RELEASER = <<~YAML
  # yaml-language-server: $schema=https://goreleaser.com/static/schema.json
  # vim: set ts=2 sw=2 tw=0 fo=cnqoj
  version: 2
  project_name: <%= project_name %>

  before:
    hooks:
      - go mod tidy
      - go generate ./...

  builds:
    - main: ./...
      env:
        - CGO_ENABLED=1
      goos:
        - linux
        - windows
      goarch:
        - amd64

  upx:
    - enabled: true

  archives:
    - formats: [tar.gz]
      # this name template makes the OS and Arch compatible with the results of `uname`.
      name_template: >-
        {{ .ProjectName }}_
        {{- title .Os }}_
        {{- if eq .Arch "amd64" }}x86_64
        {{- else if eq .Arch "386" }}i386
        {{- else }}{{ .Arch }}{{ end }}
        {{- if .Arm }}v{{ .Arm }}{{ end }}
      # use zip for windows archives
      format_overrides:
        - goos: windows
          formats: [zip]

  changelog:
    sort: asc
    filters:
      exclude:
        - "^docs:"
        - "^test:"

  nfpms:
    - maintainer: "Kakeeto Pius <piusk7003@gmail.com>"
      description: "Place description here"

      license: <%= license %>
      formats:
        - deb
        - rpm
        - apk
        - archlinux
      provides:
        - <%= bin_name %>
      bindir: /usr/bin

  release:
    github:
      owner: kakeetopius
      name: <%= project_name %>
    footer: >-

      ---
      Released by [GoReleaser](https://github.com/goreleaser/goreleaser).
YAML

GITIGNORE = <<~GIT
  bin/
  dist/
GIT

main
