# frozen_string_literal: true

# Released under the MIT License.
# Copyright, 2025, by Shopify Inc.
# Copyright, 2025, by Samuel Williams.

require_relative "../../lib/agent/context/installer"
require_relative "../../lib/agent/context/index"

include Agent::Context

def initialize(context)
	super(context)
	
	@installer = Installer.new(root: context.root)
end

attr :installer

# List all gems that have context available.
# @parameter gem [String] Optional specific gem name to list context files for.
def list(gem: nil)
	if gem
		files = @installer.list_context_files(gem)
		if files
			puts "Context files for gem '#{gem}':"
			files.each do |file|
				relative_path = Pathname.new(file).relative_path_from(Pathname.new(@installer.find_gem_with_context(gem)[:path]))
				puts "  #{relative_path}"
			end
		else
			puts "No context found for gem '#{gem}'"
		end
	else
		gems = @installer.find_gems_with_context
		if gems.any?
			puts "Gems with context available:"
			gems.each do |gem_info|
				puts "  #{gem_info[:name]} (#{gem_info[:version]})"
			end
		else
			puts "No gems with context found"
		end
	end
end

# Show the content of a specific context file.
# @parameter gem [String] The gem name.
# @parameter file [String] The context file name.
def show(gem:, file:)
	content = @installer.show_context_file(gem, file)
	if content
		puts content
	else
		puts "Context file '#{file}' not found in gem '#{gem}'"
	end
end

# Check if terminal supports colors (based on Bundler/Thor implementation)
def colors_supported?
	$stdout.tty? && ENV["TERM"] != "dumb"
end

def colors_disabled?
	!ENV["NO_COLOR"].nil? && !ENV["NO_COLOR"].empty?
end

def green(text)
	colors_supported? && !colors_disabled? ? "\e[32m#{text}\e[0m" : text
end

# Install context files from gems into the current project.
# @parameter gem [String] Optional specific gem name to install context from.
def install(gem: nil)
	if gem
		status = @installer.install_gem_context(gem)
		if status
			case status
			when :installed
				puts green("Installed context from gem '#{gem}'")
			when :updated
				puts green("Updated context from gem '#{gem}'")
			when :unchanged
				puts "Using context from gem '#{gem}'"
			end
		else
			puts "No context found for gem '#{gem}'"
		end
	else
		installed = @installer.install_all_context
		if installed.any?
			puts "Installed context from #{installed.length} gems:"
			installed.each do |gem_info|
				case gem_info[:status]
				when :installed
					puts green("  #{gem_info[:name]}")
				when :updated
					puts "  #{gem_info[:name]} #{green("(updated)")}"
				when :unchanged
					puts "  #{gem_info[:name]}"
				end
			end
		else
			puts "No gems with context found"
		end
	end

	# Update agents.md after installing context
	index = Agent::Context::Index.new(@installer.context_path)
	index.update_agents_md
end

# Update or create AGENTS.md in the project root with context section
# This follows the AGENTS.md specification for agentic coding tools
def agents_md(path = "agents.md")
	index = Agent::Context::Index.new(@installer.context_path)
	index.update_agents_md(path)
end
