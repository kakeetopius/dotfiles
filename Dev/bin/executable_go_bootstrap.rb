#!/usr/bin/env ruby
# frozen_string_literal: true

require 'erb'
require 'optparse'
require 'fileutils'

def main
  options = {
    name: ''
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
    opts.on('-n NAME', '--name NAME', 'The name of the project')
    opts.on('-h', '--help', 'Print this help message') do
      puts opts
      exit
    end
  end.parse!(into: options)

  command = ARGV.shift&.to_s
  project_name = options[:name]
  abort 'No command provided. Use go_bootstrap.rb --help for more information' if command.nil? || command.empty?
  abort 'Provide project name with --name or -n.' if project_name.nil? || project_name.empty?

  case command
  when 'cli'
    bootstrap_cli_project project_name
  else
    abort("Unknown command '#{command}'. Use 'go_bootstrap.rb --help' for more information")
  end
end

def bootstrap_cli_project(name)
  abort "#{name} already exists" if File.exist?(name)
  FileUtils.mkdir_p(name)

  tmpl_vars = {
    project_name: name
  }

  FileUtils.cd(name) do
    system 'go', 'mod', 'init', "github.com/kakeetopius/#{name}"

    main_templ = ERB.new(MAIN)
    root_templ = ERB.new(ROOT)

    File.write('main.go', main_templ.result_with_hash(tmpl_vars))
    FileUtils.mkdir_p('cmd')
    File.write('cmd/root.go', root_templ.result_with_hash(tmpl_vars))

    puts 'Pulling dependencies.............'
    system 'go', 'mod', 'tidy'

    system 'git', 'init'
    system 'git', 'add', '.'
    system 'git', 'commit', '-a', '-m', 'Initial commit by go-bootstrap'
  end
end

MAIN = <<~MAIN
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
MAIN

ROOT = <<~ROOT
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
ROOT

main
