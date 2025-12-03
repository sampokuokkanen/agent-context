# frozen_string_literal: true

# Released under the MIT License.
# Copyright, 2025, by Shopify Inc.
# Copyright, 2025, by Samuel Williams.

require "agent/context/installer"
require "tmpdir"
require "fileutils"

describe Agent::Context::Installer do
	with "fake gem with context" do
		let(:gem_root) {Dir.mktmpdir}
		let(:context_path) {File.join(gem_root, "context")}
		
		def around
			# Create a fake gem with context
			FileUtils.mkdir_p(context_path)
			File.write(File.join(context_path, "getting-started.md"), "# Getting Started\n\nThis is a test.")
			File.write(File.join(context_path, "configuration.md"), "# Configuration\n\nConfigure your gem.")
			
			# Create a real Gem::Specification for our fake gem
			fake_spec = ::Gem::Specification.new do |spec|
				spec.name = "fake-gem"
				spec.version = "1.0.0"
				spec.summary = "A fake gem for testing"
				spec.files = ["context/getting-started.md", "context/configuration.md"]
			end
			
			# Set the full_gem_path directly
			fake_spec.instance_variable_set(:@full_gem_path, gem_root)
			
			@specifications = [fake_spec]
			yield
		end
		
		it "can find gems with context" do
			helper = subject.new(specifications: @specifications)
			gems = helper.find_gems_with_context
			
			expect(gems.length).to be == 1
			expect(gems.first[:name]).to be == "fake-gem"
			expect(gems.first[:version]).to be == "1.0.0"
			expect(gems.first[:path]).to be == context_path
		end
		
		it "can find a specific gem with context" do
			helper = subject.new(specifications: @specifications)
			gem_info = helper.find_gem_with_context("fake-gem")
			
			expect(gem_info).to be_truthy
			expect(gem_info[:name]).to be == "fake-gem"
			expect(gem_info[:path]).to be == context_path
		end
		
		it "returns nil for gems without context" do
			helper = subject.new(specifications: @specifications)
			gem_info = helper.find_gem_with_context("non-existent-gem")
			expect(gem_info).to be_nil
		end
		
		it "can list context files for a gem" do
			helper = subject.new(specifications: @specifications)
			files = helper.list_context_files("fake-gem")
			
			expect(files.length).to be == 2
			expect(files).to be(:include?, File.join(context_path, "getting-started.md"))
			expect(files).to be(:include?, File.join(context_path, "configuration.md"))
		end
		
		it "can show content of a specific context file" do
			helper = subject.new(specifications: @specifications)
			content = helper.show_context_file("fake-gem", "getting-started")
			expect(content).to be == "# Getting Started\n\nThis is a test."
		end
		
		it "can show content with .md extension" do
			helper = subject.new(specifications: @specifications)
			content = helper.show_context_file("fake-gem", "getting-started.md")
			expect(content).to be == "# Getting Started\n\nThis is a test."
		end
		
		it "returns nil for non-existent files" do
			helper = subject.new(specifications: @specifications)
			content = helper.show_context_file("fake-gem", "non-existent")
			expect(content).to be_nil
		end
		
		with "installation" do
			let(:target_path) {Dir.mktmpdir}
			
			def around
				super do
					Dir.mktmpdir do |install_path|
						@target_path = install_path
						yield
					end
				end
			end
			
			it "can install context from a specific gem" do
				helper = subject.new(specifications: @specifications)
				helper.instance_variable_set(:@context_path, @target_path)
				
				result = helper.install_gem_context("fake-gem")
				expect(result).to be_truthy
				
				# Check that files were copied
				expect(File).to be(:exist?, File.join(@target_path, "fake-gem", "getting-started.md"))
				expect(File).to be(:exist?, File.join(@target_path, "fake-gem", "configuration.md"))
				
				# Check content
				content = File.read(File.join(@target_path, "fake-gem", "getting-started.md"))
				expect(content).to be == "# Getting Started\n\nThis is a test."
			end
			
			it "returns false for gems without context" do
				helper = subject.new(specifications: @specifications)
				result = helper.install_gem_context("non-existent-gem")
				expect(result).to be_falsey
			end
			
			it "can install context from all gems" do
				helper = subject.new(specifications: @specifications)
				helper.instance_variable_set(:@context_path, @target_path)

				installed = helper.install_all_context
				gem_names = installed.map { |g| g[:name] }
				expect(gem_names).to be(:include?, "fake-gem")
				expect(installed.first[:status]).to be == :installed

				# Check that files were copied
				expect(File).to be(:exist?, File.join(@target_path, "fake-gem", "getting-started.md"))
				expect(File).to be(:exist?, File.join(@target_path, "fake-gem", "configuration.md"))
			end
		end
	end
	
	with "gem without context" do
		let(:gem_root) {Dir.mktmpdir}
		
		def around
			# Create a real Gem::Specification for a gem without context
			no_context_spec = ::Gem::Specification.new do |spec|
				spec.name = "no-context-gem"
				spec.version = "1.0.0"
				spec.summary = "A fake gem without context"
				spec.files = ["lib/no-context-gem.rb"]
			end
			
			# Set the full_gem_path directly
			no_context_spec.instance_variable_set(:@full_gem_path, gem_root)
			
			@specifications = [no_context_spec]
			yield
		end
		
		it "does not find gems without context" do
			helper = subject.new(specifications: @specifications)
			gems = helper.find_gems_with_context
			expect(gems.length).to be == 0
		end
		
		it "returns nil for gems without context" do
			helper = subject.new(specifications: @specifications)
			gem_info = helper.find_gem_with_context("no-context-gem")
			expect(gem_info).to be_nil
		end
	end

	with "manifest functionality" do
		let(:gem_root) { Dir.mktmpdir }
		let(:context_path) { File.join(gem_root, "context") }

		def around
			# Create a fake gem with context
			FileUtils.mkdir_p(context_path)
			File.write(File.join(context_path, "readme.md"), "# Test Gem\n\nTest content.")

			# Create a real Gem::Specification for our fake gem
			@fake_spec = ::Gem::Specification.new do |spec|
				spec.name = "test-gem"
				spec.version = "1.0.0"
				spec.summary = "A test gem"
				spec.files = ["context/readme.md"]
			end
			@fake_spec.instance_variable_set(:@full_gem_path, gem_root)

			@specifications = [@fake_spec]

			Dir.mktmpdir do |install_path|
				@target_path = install_path
				yield
			end
		end

		with "load_manifest" do
			it "returns empty hash when manifest doesn't exist" do
				helper = subject.new(specifications: @specifications)
				helper.instance_variable_set(:@context_path, @target_path)

				manifest = helper.load_manifest
				expect(manifest).to be == {}
			end

			it "loads existing manifest file" do
				helper = subject.new(specifications: @specifications)
				helper.instance_variable_set(:@context_path, @target_path)

				# Create manifest file
				FileUtils.mkdir_p(@target_path)
				manifest_path = File.join(@target_path, "manifest.yaml")
				File.write(manifest_path, { "test-gem" => "1.0.0" }.to_yaml)

				manifest = helper.load_manifest
				expect(manifest["test-gem"]).to be == "1.0.0"
			end

			it "returns empty hash for empty manifest file" do
				helper = subject.new(specifications: @specifications)
				helper.instance_variable_set(:@context_path, @target_path)

				# Create empty manifest file
				FileUtils.mkdir_p(@target_path)
				manifest_path = File.join(@target_path, "manifest.yaml")
				File.write(manifest_path, "")

				manifest = helper.load_manifest
				expect(manifest).to be == {}
			end
		end

		with "save_manifest" do
			it "creates manifest file in context path" do
				helper = subject.new(specifications: @specifications)
				helper.instance_variable_set(:@context_path, @target_path)

				helper.save_manifest({ "test-gem" => "1.0.0" })

				manifest_path = File.join(@target_path, "manifest.yaml")
				expect(File).to be(:exist?, manifest_path)

				loaded = YAML.load_file(manifest_path)
				expect(loaded["test-gem"]).to be == "1.0.0"
			end

			it "creates context directory if it doesn't exist" do
				new_path = File.join(@target_path, "new_context")
				helper = subject.new(specifications: @specifications)
				helper.instance_variable_set(:@context_path, new_path)

				helper.save_manifest({ "test-gem" => "1.0.0" })

				expect(Dir).to be(:exist?, new_path)
			end
		end

		with "install status detection" do
			it "returns :installed for new gems" do
				helper = subject.new(specifications: @specifications)
				helper.instance_variable_set(:@context_path, @target_path)

				status = helper.install_gem_context("test-gem")
				expect(status).to be == :installed
			end

			it "returns :unchanged for same version" do
				helper = subject.new(specifications: @specifications)
				helper.instance_variable_set(:@context_path, @target_path)

				# First install
				helper.install_gem_context("test-gem")

				# Second install with same version
				status = helper.install_gem_context("test-gem")
				expect(status).to be == :unchanged
			end

			it "returns :updated when gem version changes" do
				helper = subject.new(specifications: @specifications)
				helper.instance_variable_set(:@context_path, @target_path)

				# First install
				helper.install_gem_context("test-gem")

				# Simulate version change by updating manifest
				manifest = helper.load_manifest
				manifest["test-gem"] = "0.9.0"
				helper.save_manifest(manifest)

				# Second install should detect version change
				status = helper.install_gem_context("test-gem")
				expect(status).to be == :updated
			end

			it "does not reinstall unchanged gems" do
				helper = subject.new(specifications: @specifications)
				helper.instance_variable_set(:@context_path, @target_path)

				# First install
				helper.install_gem_context("test-gem")

				# Modify the installed file
				installed_file = File.join(@target_path, "test-gem", "readme.md")
				File.write(installed_file, "Modified content")

				# Second install with same version should not overwrite
				helper.install_gem_context("test-gem")

				content = File.read(installed_file)
				expect(content).to be == "Modified content"
			end

			it "reinstalls updated gems" do
				helper = subject.new(specifications: @specifications)
				helper.instance_variable_set(:@context_path, @target_path)

				# First install
				helper.install_gem_context("test-gem")

				# Modify the installed file
				installed_file = File.join(@target_path, "test-gem", "readme.md")
				File.write(installed_file, "Modified content")

				# Simulate version change
				manifest = helper.load_manifest
				manifest["test-gem"] = "0.9.0"
				helper.save_manifest(manifest)

				# Second install should overwrite
				helper.install_gem_context("test-gem")

				content = File.read(installed_file)
				expect(content).to be == "# Test Gem\n\nTest content."
			end
		end

		with "install_all_context manifest handling" do
			it "saves manifest after installing all gems" do
				helper = subject.new(specifications: @specifications)
				helper.instance_variable_set(:@context_path, @target_path)

				helper.install_all_context

				manifest_path = File.join(@target_path, "manifest.yaml")
				expect(File).to be(:exist?, manifest_path)

				manifest = YAML.load_file(manifest_path)
				expect(manifest["test-gem"]).to be == "1.0.0"
			end

			it "returns correct status for each gem" do
				helper = subject.new(specifications: @specifications)
				helper.instance_variable_set(:@context_path, @target_path)

				# First install
				installed = helper.install_all_context
				expect(installed.first[:status]).to be == :installed

				# Unchanged install
				installed = helper.install_all_context
				expect(installed.first[:status]).to be == :unchanged

				# Simulate version change
				manifest = helper.load_manifest
				manifest["test-gem"] = "0.9.0"
				helper.save_manifest(manifest)

				# Updated install
				installed = helper.install_all_context
				expect(installed.first[:status]).to be == :updated
			end
		end

		with "extract_title and extract_description edge cases" do
			it "returns 'Documentation' when file has no header" do
				helper = subject.new(specifications: @specifications)
				helper.instance_variable_set(:@context_path, @target_path)

				lines = ["No header here", "Just plain text", "More text"]
				title = helper.send(:extract_title, lines)
				expect(title).to be == "Documentation"
			end

			it "extracts description that ends with empty line" do
				helper = subject.new(specifications: @specifications)
				helper.instance_variable_set(:@context_path, @target_path)

				lines = ["# Title", "", "First paragraph line.", "Second line of paragraph.", "", "Second paragraph."]
				description = helper.send(:extract_description, lines)
				expect(description).to be == "First paragraph line. Second line of paragraph."
			end
		end

		with "ensure_gem_index error handling" do
			it "returns fallback index when YAML loading fails" do
				helper = subject.new(specifications: @specifications)
				helper.instance_variable_set(:@context_path, @target_path)

				# Create gem directory with invalid index.yaml
				gem_dir = File.join(@target_path, "test-gem")
				FileUtils.mkdir_p(gem_dir)
				File.write(File.join(gem_dir, "index.yaml"), "invalid: yaml: [")

				gem_hash = { name: "test-gem", summary: "Test summary", metadata: {} }
				result = helper.send(:ensure_gem_index, gem_hash, gem_dir)

				expect(result["description"]).to be == "Test summary"
				expect(result["files"]).to be == []
			end

			it "uses gem name in fallback description when summary is nil" do
				helper = subject.new(specifications: @specifications)
				helper.instance_variable_set(:@context_path, @target_path)

				# Create gem directory with invalid index.yaml
				gem_dir = File.join(@target_path, "test-gem")
				FileUtils.mkdir_p(gem_dir)
				File.write(File.join(gem_dir, "index.yaml"), "invalid: yaml: [")

				gem_hash = { name: "test-gem", summary: nil, metadata: {} }
				result = helper.send(:ensure_gem_index, gem_hash, gem_dir)

				expect(result["description"]).to be == "Context files for test-gem"
			end
		end

		with "single gem install manifest saving" do
			it "saves manifest when save parameter is true" do
				helper = subject.new(specifications: @specifications)
				helper.instance_variable_set(:@context_path, @target_path)

				helper.install_gem_context("test-gem", save: true)

				manifest_path = File.join(@target_path, "manifest.yaml")
				expect(File).to be(:exist?, manifest_path)
			end

			it "does not save manifest when save parameter is false" do
				helper = subject.new(specifications: @specifications)
				helper.instance_variable_set(:@context_path, @target_path)

				helper.install_gem_context("test-gem", save: false)

				manifest_path = File.join(@target_path, "manifest.yaml")
				expect(File).not.to be(:exist?, manifest_path)
			end

			it "saves manifest by default for single gem install" do
				helper = subject.new(specifications: @specifications)
				helper.instance_variable_set(:@context_path, @target_path)

				helper.install_gem_context("test-gem")

				manifest_path = File.join(@target_path, "manifest.yaml")
				expect(File).to be(:exist?, manifest_path)
			end

			it "uses provided manifest and does not save when manifest is passed" do
				helper = subject.new(specifications: @specifications)
				helper.instance_variable_set(:@context_path, @target_path)

				external_manifest = {}
				helper.install_gem_context("test-gem", manifest: external_manifest, save: false)

				manifest_path = File.join(@target_path, "manifest.yaml")
				expect(File).not.to be(:exist?, manifest_path)
			end
		end
	end
end
