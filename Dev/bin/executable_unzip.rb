#!/usr/bin/env ruby
# frozen_string_literal: true

require 'optparse'
require 'fileutils'

def main
  options = {
    dir: '.',
    delete: false
  }

  OptionParser.new do |opts|
    opts.banner = <<~HELP
      Usage: unzip.rb [OPTIONS]

      DESCRIPTION:
        This script unzips all zip files in a directory

      OPTIONS:
    HELP
    opts.on('-d DIRECTORY', '--dir DIRECTORY', 'The directory containing the zip files.')
    opts.on('-D', '--delete', 'Delete the zip files after extracting.')
    opts.on('-h', '--help', 'Print this help message.') do
      puts opts
      exit
    end
  end.parse!(into: options)

  directory = options[:dir]
  abort "Directory #{directory} doesn't exist" unless File.exist?(directory)
  abort "#{directory} is not a directory" unless File.directory?(directory)

  dir = Dir.open(directory)
  dir.each_child do |entry|
    file_name = Pathname.new(dir) + entry

    case File.extname(file_name)
    when '.zip'
      Zip.new(file_name).unzip(delete: options[:delete])
    else
      next
    end
  end
end

class Zip
  attr_accessor :name, :base, :dir

  def initialize(name)
    name = name.to_s
    @name = name
    @base = File.basename(name, '.*')
    @dir = File.dirname(name)
  end

  def unzip(delete:)
    puts "Unzipping #{@name}............"
    outpath = if same_top_level_dir?
                @dir
              else
                Pathname.new(@dir) + @base
              end

    system 'unzip', '-n', @name, '-d', outpath.to_s

    return unless delete

    puts "Deleting #{@name}............"
    FileUtils.rm_rf(@name)
  end

  def same_top_level_dir?
    out = `unzip -Z1 #{@name}` # returns each entry separated by newline
    entries = out.split("\n")

    # extract only top level dir for each entry
    entries.map! do |value|
      value.split('/')[0]
    end

    entries&.uniq!&.length == 1
  end
end

main
