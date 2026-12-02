#!/usr/bin/env ruby
# frozen_string_literal: true

require 'optparse'

def main
  dst_locations = {
    movie: 'rpi:/mnt/Drive1/Movies/',
    serie: 'rpi:/mnt/Drive1/Series/'
  }

  OptionParser.new do |opts|
    opts.banner = <<~BANNER
      Usage: rpi_push.rb [COMMAND] [OPTIONS] ARGS...

      COMMANDS:
        movie: Push a movie to rpi.
        serie: Push a serie to rpi.

      OPTIONS:
    BANNER

    opts.on('-h', '--help', 'Print help message') do
      puts opts.help
      exit
    end
  end.parse!

  command = ARGV.shift.to_sym
  abort 'No command provided. Use rpi_push.rb --help for more information' if command.nil? || command.empty?
  abort "Invalid command #{command}. Use rpi_push.rb --help for more information" unless dst_locations.key?(command)
  abort "No #{command}s to push provided" if ARGV.empty?

  dst = dst_locations[command]

  ARGV.each do |entity|
    abort "#{command} not found" unless File.exist?(entity)
  end

  system 'rsync', '-avz', '--progress', '--verbose', *ARGV, dst
end

main
