# frozen_string_literal: true

# Writes the notices and the bill of materials of the npm packages that the
# built app carries, and checks that both list every one of them.
#
# Fledge writes notices/ for the runtime it copies into the app, and says
# that the notices of the rest are the app's to give, in a file of the
# project (its guide "Include the notices of your app's gems"). The app also
# carries the node_modules folders that rake packages installed, so rake
# build writes two files at the top of the project, just before Fledge
# copies the project into the app, and deletes them afterwards:
# THIRD-PARTY-NOTICES.txt, with an entry for each package, and
# THIRD-PARTY-SBOM.spdx.json, with a package for each, which npm sbom
# writes from the package-lock.json beside the folder. The packages come
# from the folders, never from a list. Each gem keeps its notices in its
# folder, where Fledge puts the gem whole.
#
# Some of those packages carry another project's code inside their own
# files, such as the TypeScript in @ts-morph/common's dist/typescript.js.
# Each such work (tasks/bundled_works.rb) gets an entry in
# both files, with its license text, and the build fails when a package
# has a license notice that the table of works doesn't know.
#
# A root below is the project's folder, or the folder app/ of a built app,
# which Fledge copied it into. Every path in the two files starts there.

require "json"
require "open3"
require "digest"
require_relative "bundled_works"

module NpmNotices
  # A package in a node_modules folder: its name and version, the license
  # its package.json declares, and where its folder and its license files
  # are, as paths from the root.
  Package = Data.define(:name, :version, :license, :folder, :license_files)

  Failure = BundledWorks::Failure

  LICENSE_FILE = /\A(licen[cs]e|notice|copying|unlicense)/i
  HEADING = "NPM PACKAGES THE APP CARRIES"
  BUNDLED_HEADING = "WORKS THE NPM PACKAGES BUNDLE"
  INTRODUCTION = <<~TEXT
    Third-party software that CrossLint's app carries beside its Ruby

    This file lists the npm packages that the app's built-in plugins run
    with, and the works those packages bundle. THIRD-PARTY-SBOM.spdx.json,
    beside it, is an SPDX 2.3 software bill of materials of the same. Every
    path in the two files starts at the folder that holds them.

    The notices of the Ruby, and of what Fledge added to it, are in the
    folder notices/ beside this file's folder. Each gem keeps its licenses
    and notices in its folder, in gems/ of the Ruby's gem folder.
  TEXT
  NO_VERSION = "not stated in the files that carry it"
  NOTICES = "THIRD-PARTY-NOTICES.txt"
  SBOM = "THIRD-PARTY-SBOM.spdx.json"
  NO_SBOM = { "packages" => [], "relationships" => [] }.freeze

  # What marks a folder that a tool makes, which Fledge leaves out of the
  # app: each fixture's node_modules (rake fixtures), and build/dist.
  TAG = "CACHEDIR.TAG"

  extend self

  # The paths of the two files in +root+.
  def files(root) = [NOTICES, SBOM].map { |file| File.join(root, file) }

  # Every package in the node_modules folders under +root+ that the app
  # carries, the folders a package holds in its own node_modules included.
  def installed(root)
    modules = Dir.glob("**/node_modules", base: root).reject { |path| path.match?(%r{(\A|/)node_modules/}) || tagged?(root, path) }
    modules.sort.flat_map { |path| packages_in(root, path) }
  end

  # Whether the folder +path+, or one above it in +root+, has the TAG.
  def tagged?(root, path)
    Pathname(path).ascend.any? { |folder| File.file?(File.join(root, folder, TAG)) }
  end

  def packages_in(root, modules)
    names = Dir.children(File.join(root, modules)).reject { |child| child.start_with?(".") }.sort.flat_map do |child|
      child.start_with?("@") ? Dir.children(File.join(root, modules, child)).sort.map { |name| "#{child}/#{name}" } : [child]
    end
    names.flat_map do |name|
      folder = "#{modules}/#{name}"
      [package(root, folder, name), *(packages_in(root, "#{folder}/node_modules") if File.directory?(File.join(root, folder, "node_modules")))]
    end
  end

  def package(root, folder, name)
    manifest = begin
      JSON.parse(File.read(File.join(root, folder, "package.json")))
    rescue Errno::ENOENT
      raise Failure, "#{folder} has no package.json"
    end
    files = Dir.children(File.join(root, folder)).select { |child| child.match?(LICENSE_FILE) && File.file?(File.join(root, folder, child)) }.sort
    Package.new(name: manifest.fetch("name", name), version: manifest.fetch("version"), license: license(manifest),
      folder:, license_files: files.map { |file| "#{folder}/#{file}" })
  end

  # The license a package.json declares: an SPDX expression, or in an old
  # package, an object or a list of them.
  def license(manifest)
    declared = manifest["license"] || manifest["licenses"]
    declared = declared.map { |each| each.is_a?(Hash) ? each["type"] : each }.join(" OR ") if declared.is_a?(Array)
    declared = declared["type"] if declared.is_a?(Hash)
    declared unless declared.to_s.empty?
  end

  # Writes the two files into +root+, for the packages it has and the works
  # they bundle (BundledWorks). +sbom+ gives the SPDX document that lists
  # the packages a package-lock.json locks, for the folder that holds the
  # lockfile. +release+ gives the license files of a BundledWorks::Release,
  # as BundledWorks.npm_release does, and fails when the tarball isn't the
  # one the table lists.
  def write(root, sbom: method(:npm_sbom), release: BundledWorks.method(:npm_release))
    found = installed(root)
    documents = lockfile_folders(root, found).to_h { |folder| [folder, sbom.call(File.join(root, folder))] }
    check_lockfiles_match(found, documents)
    works = BundledWorks.find(root, found)
    unknown = BundledWorks.unknown(root, found, works)
    raise Failure, unknown.join("\n") unless unknown.empty?

    texts = works.to_h { |work| [work, work.release ? release.call(work.release) : {}] }
    notices = notices_of(found, documents, texts)
    bill = bill_of(documents, texts.keys)
    File.binwrite(File.join(root, NOTICES), notices)
    File.binwrite(File.join(root, SBOM), "#{JSON.pretty_generate(bill)}\n")
  end

  # The folders that hold a package-lock.json for the node_modules
  # folders of +found+.
  def lockfile_folders(root, found)
    folders = found.map { |package| package.folder.sub(%r{/node_modules/.*}, "") }.uniq
    folders.each do |folder|
      raise Failure, "#{folder}/node_modules has packages, and no #{folder}/package-lock.json says where they come from" unless File.file?(File.join(root, folder, "package-lock.json"))
    end
    folders
  end

  # npm sbom, which reads the lockfile in +folder+ and no registry, for
  # what npm ci --omit=dev installs there.
  def npm_sbom(folder)
    output, error, status = Open3.capture3("npm", "sbom", "--sbom-format", "spdx", "--omit=dev", "--package-lock-only", "--offline", chdir: folder)
    raise Failure, "npm sbom failed in #{folder}:\n#{error}" unless status.success?

    JSON.parse(output)
  end

  # Fails when the packages a lockfile lists aren't the packages in its
  # node_modules folder: the lock and the folder disagree about what the
  # app carries.
  def check_lockfiles_match(found, documents)
    documents.each do |folder, document|
      locked = locked_packages(document).map { |package| [package["name"], package["versionInfo"]] }.sort
      here = found.select { |package| package.folder.start_with?("#{folder}/node_modules/") }.map { |package| [package.name, package.version] }.sort
      next if locked == here

      raise Failure, "#{folder}/package-lock.json locks #{locked.inspect}, and #{folder}/node_modules holds #{here.inspect}"
    end
  end

  # The packages of an npm SBOM document, less the package that has the
  # lockfile, which is the folder's own.
  def locked_packages(document) = document.fetch("packages").reject { |package| document.fetch("documentDescribes").include?(package["SPDXID"]) }

  def notices_of(found, documents, works)
    sources = documents.values.flat_map { |document| locked_packages(document) }.to_h { |package| [[package["name"], package["versionInfo"]], package["downloadLocation"]] }
    entries = found.map { |package| entry(package, sources.fetch([package.name, package.version])) }
    "#{INTRODUCTION}\n\n#{HEADING}\n\nThe app carries these npm packages, which npm installed from the package-lock.json beside each node_modules folder.\n" \
      "Each package keeps its license files in its own folder, at the path in its entry.\n\n#{entries.join("\n")}#{bundled_section(works)}#{license_texts(works)}"
  end

  # The section for the works that the packages bundle, which is empty
  # when they bundle none.
  def bundled_section(works)
    return "" if works.empty?

    "\n\n#{BUNDLED_HEADING}\n\nThe npm packages above carry these works inside their files, which no package.json lists.\n" \
      "A work's license text is in the file of its entry, or below, under LICENSE TEXTS.\n\n#{works.map { |work, texts| bundled_entry(work, texts) }.join("\n")}"
  end

  def bundled_entry(work, texts)
    license_text = texts.empty? ? work.places.map { |place| "#{place.file}, in the notice at line #{place.line}" }.join("; ") : "#{texts.keys.map { |file| "#{work.folder}/#{file}" }.join(', ')}, below"
    <<~ENTRY
      #{work.work.name} (bundled work)
        Version: #{work.version || NO_VERSION}
        License: #{work.work.license}
        Copyright: #{work.copyright || 'not stated in the files that carry it'}
        Bundled in: #{work.places.map(&:package).uniq.map { |package| "#{package.name} #{package.version}" }.join(', ')}
        Ships as: code in #{work.places.map(&:file).join(', ')}
        Source: #{work.source}
        License text: #{license_text}
    ENTRY
  end

  # The license files of the works that npm packages release, which are
  # empty when no work has any.
  def license_texts(works)
    texts = works.flat_map { |work, files| files.map { |file, text| "\n=== #{work.folder}/#{file}\n\n#{text.strip}\n" } }
    texts.empty? ? "" : "\n\nLICENSE TEXTS\n#{texts.join}"
  end

  def entry(package, source)
    raise Failure, "#{package.folder} declares no license" unless package.license
    raise Failure, "#{package.folder} has no license file" if package.license_files.empty?

    "#{package.name} (npm package)\n  Version: #{package.version}\n  License: #{package.license}\n  Ships as: files under #{package.folder}\n" \
      "  Source: #{source}\n  License text: #{package.license_files.join(', ')}\n"
  end

  # The SPDX document of the packages of each npm SBOM in +documents+ (by
  # the folder of its lockfile) and what they depend on. +works+ are the
  # works the packages bundle, each a package that the packages carrying it
  # contain.
  def bill_of(documents, works)
    added = documents.flat_map { |folder, npm| npm.fetch("packages").map { |package| located(package, folder) } }
    packages = added + works.map { |work| bundled_package(work) }
    clash = packages.map { |package| package["SPDXID"] }.tally.find { |_, count| count > 1 }
    raise Failure, "#{SBOM} would have two packages with the id #{clash.first}" if clash

    npm = documents.values
    {
      "spdxVersion" => "SPDX-2.3",
      "dataLicense" => "CC0-1.0",
      "SPDXID" => "SPDXRef-DOCUMENT",
      "name" => "The npm packages that CrossLint's app carries, beside Fledge's runtime and the gems",
      "documentNamespace" => "https://github.com/setdef/CrossLint/spdx/npm-#{Digest::SHA256.hexdigest(JSON.generate(packages))[0, 16]}",
      "creationInfo" => {
        "created" => npm.map { |each| each.dig("creationInfo", "created") }.max,
        "creators" => npm.flat_map { |each| each.dig("creationInfo", "creators") }.uniq,
      },
      "documentDescribes" => npm.flat_map { |each| each.fetch("documentDescribes") },
      "packages" => packages,
      "relationships" => npm.flat_map { |each| each.fetch("relationships") } + works.flat_map { |work| contains(work, added) },
    }
  end

  # A work that packages bundle, as an SPDX package: SPDX 2.3 has a
  # package that contains another, and a work no lockfile locks is a
  # package of its own.
  def bundled_package(work)
    {
"SPDXID" => work.spdx_id,
"name" => work.work.name,
"versionInfo" => work.version,
"downloadLocation" => work.source,
"filesAnalyzed" => false,
"licenseDeclared" => work.work.license,
"licenseConcluded" => "NOASSERTION",
"copyrightText" => work.copyright || "NOASSERTION",
"comment" => "Ships as: code in #{work.places.map(&:file).join(', ')}",
"externalRefs" => (work.work.release ? [{ "referenceCategory" => "PACKAGE-MANAGER", "referenceType" => "purl", "referenceLocator" => "pkg:npm/#{work.work.release}@#{work.version}" }] : nil),
}.compact
  end

  # The relationships from each package of +added+ that carries +work+ to it.
  def contains(work, added)
    work.places.map(&:package).uniq.map do |package|
      carrier = added.find { |each| each["name"] == package.name && each["versionInfo"] == package.version }
      raise Failure, "#{SBOM} would have no package for #{package.name} #{package.version}, which carries #{work.work.name}" unless carrier

      { "spdxElementId" => carrier["SPDXID"], "relationshipType" => "CONTAINS", "relatedSpdxElement" => work.spdx_id }
    end
  end

  # An npm SBOM's +package+ with a comment that says where the app has it, as Fledge's SBOM says it of the runtime's.
  def located(package, folder)
    where = [folder, package["packageFileName"].to_s].reject(&:empty?).join("/")
    package.merge("comment" => "Ships as: files under #{where}")
  end

  # What the two files in +root+ lack of the packages it carries, as a list
  # of sentences. It reads the folders that +root+ holds, as #installed
  # does, and not what #write wrote. A file that isn't there lacks them all.
  def problems(root)
    notices, bill = files(root).map { |file| File.file?(file) ? File.binread(file) : nil }
    notices ||= ""
    document = bill ? JSON.parse(bill) : NO_SBOM
    packages = installed(root)
    works = BundledWorks.find(root, packages)
    packages.flat_map { |package| package_problems(package, notices, document) } + works.flat_map { |work| work_problems(work, notices, document) } +
      BundledWorks.unknown(root, packages, works)
  end

  def package_problems(package, notices, document)
    label = "#{package.name} #{package.version} (#{package.license})"
    listed = notices.include?("#{package.name} (npm package)\n  Version: #{package.version}\n  License: #{package.license}\n".b)
    found = document.fetch("packages").any? { |each| each["name"] == package.name && each["versionInfo"] == package.version && each["licenseDeclared"] == package.license }
    [("#{NOTICES} lacks #{label}" unless listed), ("#{SBOM} lacks #{label}" unless found)].compact
  end

  # What the notices and the SBOM lack of a bundled +work+: its entry, its
  # license text when a release has it, and the SBOM's package and the
  # relationship from each package that carries it.
  def work_problems(work, notices, document)
    label = "#{work.work.name} #{work.version} (#{work.work.license})".squeeze(" ")
    listed = notices.include?("#{work.work.name} (bundled work)\n  Version: #{work.version || NO_VERSION}\n  License: #{work.work.license}\n".b)
    texted = !work.release || notices.match?(%r{^=== #{Regexp.escape(work.folder)}/licen[cs]e}i)
    packages = document.fetch("packages")
    found = packages.any? { |each| each["SPDXID"] == work.spdx_id && each["name"] == work.work.name && each["licenseDeclared"] == work.work.license }
    relationships = document.fetch("relationships").map { |each| each.values_at("spdxElementId", "relationshipType", "relatedSpdxElement") }
    related = work.places.map(&:package).uniq.all? do |package|
      carrier = packages.find { |each| each["name"] == package.name && each["versionInfo"] == package.version }
      carrier && relationships.include?([carrier["SPDXID"], "CONTAINS", work.spdx_id])
    end
    [
      ("#{NOTICES} lacks #{label}" unless listed),
      ("#{NOTICES} lacks the license text of #{label}" unless texted),
      ("#{SBOM} lacks #{label}" unless found),
      ("#{SBOM} lacks the relationships that say each package carrying #{label} contains it" unless related),
].compact
  end
end
