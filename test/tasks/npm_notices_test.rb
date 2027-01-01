# frozen_string_literal: true

require "test_helper"
require "json"
require_relative "../../tasks/npm_notices"

# tasks/npm_notices.rb on a project's folder, which a built app's folder
# app/ is a copy of, with the packages rake packages installed in a
# plugin's node_modules.
class NpmNoticesTest < Minitest::Test
  include TestHelper

  PLUGIN = "plugins/example"
  APACHE_HEADER = "/*! *****\nCopyright (c) Microsoft Corporation. All rights reserved.\nLicensed under the Apache License, Version 2.0 (the \"License\"); you may not use\n" \
    "this file except in compliance with the License.\n***** */\n\n"
  BSD_HEADER = "/******\nCopyright (c) Microsoft Corporation.\n\nPermission to use, copy, modify, and/or distribute this software for any\npurpose with or without fee is hereby granted.\n***** */\n"
  # The license files at the top of typescript@6.0.2, as npm pack gives them.
  TYPESCRIPT_INTEGRITY = "sha512-bGdAIrZ0wiGDo5l8c++HWtbaNCWTS4UTv7RaTH/ThVIgjkveJt83m74bBHMJkuCbslY8ixgLBVZJIOiQlQTjfQ=="
  RELEASE = { "LICENSE.txt" => "Apache License\nVersion 2.0, January 2004\n", "ThirdPartyNoticeText.txt" => "Third party notices\n" }.freeze

  def setup
    @root = Dir.mktmpdir("npm-notices")
    write(@root, "#{PLUGIN}/package-lock.json", "{}")
    install("ts-morph", "28.0.0", license: "MIT")
    install("@ts-morph/common", "0.29.1", license: "MIT")
  end

  def teardown
    FileUtils.remove_entry(@root)
  end

  def test_finds_each_package_in_a_node_modules_folder_a_scoped_one_and_one_in_a_packages_own_node_modules
    install("minimatch", "11.0.9", license: "BlueOak-1.0.0", at: "#{PLUGIN}/node_modules/ts-morph/node_modules")

    assert_equal [["@ts-morph/common", "0.29.1"], ["ts-morph", "28.0.0"], ["minimatch", "11.0.9"]],
      NpmNotices.installed(@root).map { |package| [package.name, package.version] }
  end

  def test_gives_each_package_its_folder_and_its_license_files_as_paths_from_the_root
    write(@root, "#{PLUGIN}/node_modules/ts-morph/NOTICE.txt", "Notice")
    write(@root, "#{PLUGIN}/node_modules/ts-morph/README.md", "Not a license")

    package = NpmNotices.installed(@root).find { |each| each.name == "ts-morph" }

    assert_equal ["#{PLUGIN}/node_modules/ts-morph", ["#{PLUGIN}/node_modules/ts-morph/LICENSE", "#{PLUGIN}/node_modules/ts-morph/NOTICE.txt"]],
      [package.folder, package.license_files]
  end

  def test_leaves_out_what_npm_keeps_in_node_modules_besides_packages
    write(@root, "#{PLUGIN}/node_modules/.package-lock.json", "{}")
    write(@root, "#{PLUGIN}/node_modules/.bin/tool", "")

    assert_equal %w[@ts-morph/common ts-morph], NpmNotices.installed(@root).map(&:name)
  end

  def test_finds_the_packages_of_every_node_modules_folder_in_the_app
    install("left-pad", "1.3.0", license: "WTFPL", at: "docs/node_modules")

    assert_includes NpmNotices.installed(@root).map(&:name), "left-pad"
  end

  def test_reads_the_license_of_an_old_package_from_its_object_or_its_list
    install("old", "1.0.0", manifest: { "license" => { "type" => "ISC" } })
    install("older", "1.0.0", manifest: { "licenses" => [{ "type" => "MIT" }, { "type" => "Apache-2.0" }] })
    install("none", "1.0.0", manifest: {})

    assert_equal [["none", nil], ["old", "ISC"], ["older", "MIT OR Apache-2.0"]],
      NpmNotices.installed(@root).map { |package| [package.name, package.license] }.reject { |name, _| name.start_with?("@", "ts-") }.sort
  end

  def test_refuses_a_folder_in_node_modules_that_is_no_package
    FileUtils.mkdir_p(File.join(@root, PLUGIN, "node_modules/stray"))

    error = assert_raises(NpmNotices::Failure) { NpmNotices.installed(@root) }

    assert_equal "#{PLUGIN}/node_modules/stray has no package.json", error.message
  end

  def test_gives_each_package_an_entry_in_the_notices
    NpmNotices.write(@root, sbom: sbom_of("@ts-morph/common" => "0.29.1", "ts-morph" => "28.0.0"))

    notices = File.binread(File.join(@root, "THIRD-PARTY-NOTICES.txt"))

    assert_equal <<~SECTION, notices[/NPM PACKAGES THE APP CARRIES.*/m]
      NPM PACKAGES THE APP CARRIES

      The app carries these npm packages, which npm installed from the package-lock.json beside each node_modules folder.
      Each package keeps its license files in its own folder, at the path in its entry.

      @ts-morph/common (npm package)
        Version: 0.29.1
        License: MIT
        Ships as: files under #{PLUGIN}/node_modules/@ts-morph/common
        Source: https://registry.npmjs.org/@ts-morph/common/-/common-0.29.1.tgz
        License text: #{PLUGIN}/node_modules/@ts-morph/common/LICENSE

      ts-morph (npm package)
        Version: 28.0.0
        License: MIT
        Ships as: files under #{PLUGIN}/node_modules/ts-morph
        Source: https://registry.npmjs.org/ts-morph/-/ts-morph-28.0.0.tgz
        License text: #{PLUGIN}/node_modules/ts-morph/LICENSE
    SECTION
    assert notices.start_with?("Third-party software that CrossLint's app carries beside its Ruby\n")
  end

  def test_adds_the_packages_of_the_lockfile_to_the_sbom_with_where_the_app_has_each
    NpmNotices.write(@root, sbom: sbom_of("@ts-morph/common" => "0.29.1", "ts-morph" => "28.0.0"))

    added = JSON.parse(File.binread(File.join(@root, "THIRD-PARTY-SBOM.spdx.json")))["packages"]

    assert_equal [
      ["example-plugin", "Ships as: files under #{PLUGIN}"],
      ["@ts-morph/common", "Ships as: files under #{PLUGIN}/node_modules/@ts-morph/common"],
      ["ts-morph", "Ships as: files under #{PLUGIN}/node_modules/ts-morph"],
], added.map { |package| package.values_at("name", "comment") }
  end

  def test_writes_a_document_of_spdx_2_3_with_npm_as_its_creator_and_the_relationships_of_the_lockfile
    NpmNotices.write(@root, sbom: locked)

    sbom = JSON.parse(File.binread(File.join(@root, "THIRD-PARTY-SBOM.spdx.json")))

    assert_equal ["SPDX-2.3", "CC0-1.0", "SPDXRef-DOCUMENT", ["SPDXRef-Package-example-plugin"]], sbom.values_at("spdxVersion", "dataLicense", "SPDXID", "documentDescribes")
    assert_equal({ "created" => "2026-11-22T09:13:41Z", "creators" => ["Tool: npm/cli-11.20.0"] }, sbom["creationInfo"])
    assert_equal [
      ["SPDXRef-DOCUMENT", "DESCRIBES", "SPDXRef-Package-example-plugin"],
      ["SPDXRef-Package-ts-morph.common-0.29.1", "DEPENDENCY_OF", "SPDXRef-Package-example-plugin"],
      ["SPDXRef-Package-ts-morph-28.0.0", "DEPENDENCY_OF", "SPDXRef-Package-example-plugin"],
], sbom["relationships"].map { |each| each.values_at("spdxElementId", "relationshipType", "relatedSpdxElement") }
  end

  def test_gives_the_documents_of_two_sets_of_packages_two_namespaces
    namespaces = ["28.0.0", "29.0.0"].map do |version|
      install("ts-morph", version)
      NpmNotices.write(@root, sbom: sbom_of("@ts-morph/common" => "0.29.1", "ts-morph" => version))
      JSON.parse(File.binread(File.join(@root, "THIRD-PARTY-SBOM.spdx.json")))["documentNamespace"]
    end

    namespaces.each { |namespace| assert_match(%r{\Ahttps://github\.com/setdef/CrossLint/spdx/npm-\h{16}\z}, namespace) }
    refute_equal(*namespaces)
  end

  def test_refuses_two_packages_with_one_id
    install("ts-morph", "28.0.0", at: "plugins/other/node_modules")
    install("@ts-morph/common", "0.29.1", at: "plugins/other/node_modules")
    write(@root, "plugins/other/package-lock.json", "{}")

    error = assert_raises(NpmNotices::Failure) { NpmNotices.write(@root, sbom: locked) }

    assert_equal "THIRD-PARTY-SBOM.spdx.json would have two packages with the id SPDXRef-Package-example-plugin", error.message
  end

  def test_leaves_out_the_packages_of_a_folder_that_a_tool_marked_as_one_it_makes
    install("left-pad", "1.3.0", at: "#{PLUGIN}/test/fixture/node_modules")
    write(@root, "#{PLUGIN}/test/fixture/node_modules/CACHEDIR.TAG", "")
    install("left-pad", "1.3.0", at: "build/dist/App/app/node_modules")
    write(@root, "build/dist/CACHEDIR.TAG", "")

    assert_equal %w[@ts-morph/common ts-morph], NpmNotices.installed(@root).map(&:name)
  end

  def test_refuses_node_modules_with_no_lockfile_beside_it
    File.delete(File.join(@root, PLUGIN, "package-lock.json"))

    error = assert_raises(NpmNotices::Failure) { NpmNotices.write(@root, sbom: sbom_of({})) }

    assert_equal "#{PLUGIN}/node_modules has packages, and no #{PLUGIN}/package-lock.json says where they come from", error.message
  end

  def test_refuses_a_lockfile_whose_packages_are_not_the_ones_in_node_modules
    error = assert_raises(NpmNotices::Failure) { NpmNotices.write(@root, sbom: sbom_of("ts-morph" => "28.0.0", "typescript" => "6.0.3")) }

    assert_equal %(#{PLUGIN}/package-lock.json locks [["ts-morph", "28.0.0"], ["typescript", "6.0.3"]], ) +
      %(and #{PLUGIN}/node_modules holds [["@ts-morph/common", "0.29.1"], ["ts-morph", "28.0.0"]]), error.message
  end

  def test_refuses_a_package_that_declares_no_license
    install("none", "1.0.0", manifest: {})

    error = assert_raises(NpmNotices::Failure) { NpmNotices.write(@root, sbom: sbom_of("@ts-morph/common" => "0.29.1", "ts-morph" => "28.0.0", "none" => "1.0.0")) }

    assert_equal "#{PLUGIN}/node_modules/none declares no license", error.message
  end

  def test_refuses_a_package_with_no_license_file
    File.delete(File.join(@root, PLUGIN, "node_modules/ts-morph/LICENSE"))

    error = assert_raises(NpmNotices::Failure) { NpmNotices.write(@root, sbom: sbom_of("@ts-morph/common" => "0.29.1", "ts-morph" => "28.0.0")) }

    assert_equal "#{PLUGIN}/node_modules/ts-morph has no license file", error.message
  end

  def test_finds_every_package_missing_from_the_notices_and_the_sbom_of_an_app_nothing_was_added_to
    assert_equal [
      "THIRD-PARTY-NOTICES.txt lacks @ts-morph/common 0.29.1 (MIT)",
      "THIRD-PARTY-SBOM.spdx.json lacks @ts-morph/common 0.29.1 (MIT)",
      "THIRD-PARTY-NOTICES.txt lacks ts-morph 28.0.0 (MIT)",
      "THIRD-PARTY-SBOM.spdx.json lacks ts-morph 28.0.0 (MIT)",
], NpmNotices.problems(@root)
  end

  def test_finds_no_package_missing_once_the_packages_were_added
    NpmNotices.write(@root, sbom: sbom_of("@ts-morph/common" => "0.29.1", "ts-morph" => "28.0.0"))

    assert_empty NpmNotices.problems(@root)
  end

  def test_finds_a_package_the_app_carries_that_the_lockfile_it_was_added_from_did_not_list
    NpmNotices.write(@root, sbom: sbom_of("@ts-morph/common" => "0.29.1", "ts-morph" => "28.0.0"))
    install("minimatch", "11.0.9", license: "BlueOak-1.0.0")

    assert_equal ["THIRD-PARTY-NOTICES.txt lacks minimatch 11.0.9 (BlueOak-1.0.0)", "THIRD-PARTY-SBOM.spdx.json lacks minimatch 11.0.9 (BlueOak-1.0.0)"], NpmNotices.problems(@root)
  end

  def test_finds_a_package_whose_version_or_license_the_notices_or_the_sbom_give_otherwise
    NpmNotices.write(@root, sbom: sbom_of("@ts-morph/common" => "0.29.1", "ts-morph" => "28.0.0"))
    notices = File.join(@root, "THIRD-PARTY-NOTICES.txt")
    File.binwrite(notices, File.binread(notices).sub("Version: 28.0.0", "Version: 27.0.0"))
    sbom = File.join(@root, "THIRD-PARTY-SBOM.spdx.json")
    File.binwrite(sbom, File.binread(sbom).sub('"licenseDeclared": "MIT"', %("licenseDeclared": "ISC")))

    assert_equal ["THIRD-PARTY-SBOM.spdx.json lacks @ts-morph/common 0.29.1 (MIT)", "THIRD-PARTY-NOTICES.txt lacks ts-morph 28.0.0 (MIT)"], NpmNotices.problems(@root)
  end

  def test_gives_the_typescript_that_a_package_bundles_an_entry_of_its_own_and_the_license_texts_of_its_release
    bundle_typescript
    asked = []

    NpmNotices.write(@root, sbom: locked, release: -> (release) {
      asked << release
      RELEASE
    })

    notices = File.binread(File.join(@root, "THIRD-PARTY-NOTICES.txt"))

    assert_equal [BundledWorks::Release.new(work: "TypeScript", package: "typescript", version: "6.0.2", integrity: TYPESCRIPT_INTEGRITY)], asked
    assert_equal <<~ENTRY, notices[/TypeScript \(bundled work\).*?(?=\n\nLICENSE TEXTS)/m]
      TypeScript (bundled work)
        Version: 6.0.2
        License: Apache-2.0
        Copyright: Copyright (c) Microsoft Corporation. All rights reserved.
        Bundled in: @ts-morph/common 0.29.1
        Ships as: code in #{PLUGIN}/node_modules/@ts-morph/common/dist/typescript.js
        Source: https://registry.npmjs.org/typescript/-/typescript-6.0.2.tgz
        License text: typescript-6.0.2/LICENSE.txt, typescript-6.0.2/ThirdPartyNoticeText.txt, below
    ENTRY
    assert notices.end_with?("LICENSE TEXTS\n\n=== typescript-6.0.2/LICENSE.txt\n\nApache License\nVersion 2.0, January 2004\n" \
      "\n=== typescript-6.0.2/ThirdPartyNoticeText.txt\n\nThird party notices\n")
  end

  def test_asks_for_a_version_of_typescript_the_table_lists_no_integrity_for_with_none_so_that_a_new_version_fails_until_one_is_listed
    bundle_typescript("6.0.3")
    asked = []

    NpmNotices.write(@root, sbom: locked, release: -> (release) {
      asked << release.integrity
      RELEASE
    })

    assert_equal [nil], asked
  end

  def test_stops_at_a_tarball_of_a_bundled_work_that_fails_its_integrity_check_and_writes_nothing
    bundle_typescript

    error = assert_raises(NpmNotices::Failure) { NpmNotices.write(@root, sbom: locked, release: -> (_) { raise NpmNotices::Failure, "TypeScript 6.0.2: the tarball differs" }) }

    assert_equal "TypeScript 6.0.2: the tarball differs", error.message
    NpmNotices.files(@root).each { |file| refute_path_exists file }
  end

  def test_passes_on_the_notice_file_that_the_release_of_a_bundled_work_has
    bundle_typescript

    NpmNotices.write(@root, sbom: locked, release: -> (*) { RELEASE.merge("NOTICE.txt" => "Notice of the work\n") })

    notices = File.binread(File.join(@root, "THIRD-PARTY-NOTICES.txt"))

    assert_includes notices, "License text: typescript-6.0.2/LICENSE.txt, typescript-6.0.2/ThirdPartyNoticeText.txt, typescript-6.0.2/NOTICE.txt, below"
    assert notices.end_with?("\n=== typescript-6.0.2/ThirdPartyNoticeText.txt\n\nThird party notices\n\n=== typescript-6.0.2/NOTICE.txt\n\nNotice of the work\n")
  end

  def test_adds_a_bundled_work_to_the_sbom_as_a_package_that_the_package_carrying_it_contains
    bundle_typescript

    NpmNotices.write(@root, sbom: locked, release: -> (*) { RELEASE })

    sbom = JSON.parse(File.binread(File.join(@root, "THIRD-PARTY-SBOM.spdx.json")))

    assert_equal({
"SPDXID" => "SPDXRef-Package-bundled-TypeScript-6.0.2",
"name" => "TypeScript",
"versionInfo" => "6.0.2",
"downloadLocation" => "https://registry.npmjs.org/typescript/-/typescript-6.0.2.tgz",
"filesAnalyzed" => false,
"licenseDeclared" => "Apache-2.0",
"licenseConcluded" => "NOASSERTION",
"copyrightText" => "Copyright (c) Microsoft Corporation. All rights reserved.",
"comment" => "Ships as: code in #{PLUGIN}/node_modules/@ts-morph/common/dist/typescript.js",
"externalRefs" => [{ "referenceCategory" => "PACKAGE-MANAGER", "referenceType" => "purl", "referenceLocator" => "pkg:npm/typescript@6.0.2" }],
},
      sbom["packages"].last)
    assert_equal ["SPDXRef-Package-ts-morph.common-0.29.1", "CONTAINS", "SPDXRef-Package-bundled-TypeScript-6.0.2"], sbom["relationships"].last.values_at("spdxElementId", "relationshipType", "relatedSpdxElement")
  end

  def test_gives_a_work_that_keeps_its_license_in_the_files_that_carry_it_an_entry_that_points_to_the_notice_and_asks_no_release
    install("path-browserify", "1.0.1", license: "MIT")
    write(@root, "#{PLUGIN}/node_modules/path-browserify/index.js", "// 'path' module extracted from Node.js v8.11.1 (only the posix part)\n\n// Copyright Joyent, Inc. and other Node contributors.\n//\n// Permission is hereby granted\n")

    NpmNotices.write(@root, sbom: sbom_of("@ts-morph/common" => "0.29.1", "ts-morph" => "28.0.0", "path-browserify" => "1.0.1"), release: -> (*) { flunk "asked for a release" })

    assert_includes File.binread(File.join(@root, "THIRD-PARTY-NOTICES.txt")), <<~ENTRY
      Node.js (bundled work)
        Version: 8.11.1
        License: MIT
        Copyright: Copyright Joyent, Inc. and other Node contributors
        Bundled in: path-browserify 1.0.1
        Ships as: code in #{PLUGIN}/node_modules/path-browserify/index.js
        Source: https://github.com/nodejs/node/tree/v8.11.1
        License text: #{PLUGIN}/node_modules/path-browserify/index.js, in the notice at line 3
    ENTRY
  end

  def test_gives_a_work_that_says_no_version_a_package_without_one_and_a_relationship_from_each_package_that_carries_it
    bundle_tslib

    NpmNotices.write(@root, sbom: locked, release: -> (*) { flunk "asked for a release" })

    sbom = JSON.parse(File.binread(File.join(@root, "THIRD-PARTY-SBOM.spdx.json")))
    work = sbom["packages"].find { |package| package["name"] == "tslib" }

    assert_includes File.binread(File.join(@root, "THIRD-PARTY-NOTICES.txt")), "tslib (bundled work)\n  Version: not stated in the files that carry it\n  License: 0BSD\n"
    assert_equal ["SPDXRef-Package-bundled-tslib", nil, "0BSD"], work.values_at("SPDXID", "versionInfo", "licenseDeclared")
    assert_equal [["SPDXRef-Package-ts-morph-28.0.0", "CONTAINS", "SPDXRef-Package-bundled-tslib"], ["SPDXRef-Package-ts-morph.common-0.29.1", "CONTAINS", "SPDXRef-Package-bundled-tslib"]],
      sbom["relationships"].select { |each| each["relationshipType"] == "CONTAINS" }.map { |each| each.values_at("spdxElementId", "relationshipType", "relatedSpdxElement") }.sort
  end

  def test_refuses_a_bundled_work_whose_version_no_file_says
    write(@root, "#{PLUGIN}/node_modules/@ts-morph/common/dist/typescript.js", "#{APACHE_HEADER}var ts = {};\n")

    error = assert_raises(NpmNotices::Failure) { NpmNotices.write(@root, sbom: locked, release: -> (*) { RELEASE }) }

    assert_equal "#{PLUGIN}/node_modules/@ts-morph/common/dist/typescript.js holds TypeScript, and no file that holds it says which version", error.message
  end

  def test_refuses_a_license_notice_in_a_file_of_a_package_that_the_works_it_knows_do_not_hold
    write(@root, "#{PLUGIN}/node_modules/ts-morph/dist/vendored.js", "/* Licensed under the MIT License */\n")

    error = assert_raises(NpmNotices::Failure) { NpmNotices.write(@root, sbom: locked) }

    assert_equal "#{PLUGIN}/node_modules/ts-morph/dist/vendored.js has a license notice of a work that tasks/bundled_works.rb doesn't know", error.message
  end

  def test_accepts_the_license_notice_that_a_package_keeps_in_its_own_source_files_when_its_entry_credits_that_license_and_holder
    own_header("ts-morph", "Copyright (c) 2017 David Sherret\n// Permission is hereby granted, free of charge, to any person obtaining a copy\n")

    NpmNotices.write(@root, sbom: locked)

    assert_empty NpmNotices.problems(@root)
  end

  def test_refuses_a_license_notice_in_a_source_file_of_a_package_that_names_a_holder_the_packages_license_file_does_not
    own_header("ts-morph", "Copyright (c) 2019 Julian Gruber\n// Permission is hereby granted, free of charge, to any person obtaining a copy\n")

    error = assert_raises(NpmNotices::Failure) { NpmNotices.write(@root, sbom: locked) }

    assert_equal "#{PLUGIN}/node_modules/ts-morph/dist/own.js has a license notice of a work that tasks/bundled_works.rb doesn't know", error.message
  end

  def test_refuses_a_license_notice_in_a_source_file_of_a_package_that_states_a_license_the_package_does_not_declare
    own_header("ts-morph", "Copyright (c) 2017 David Sherret\n// Licensed under the Apache License, Version 2.0\n")

    error = assert_raises(NpmNotices::Failure) { NpmNotices.write(@root, sbom: locked) }

    assert_equal "#{PLUGIN}/node_modules/ts-morph/dist/own.js has a license notice of a work that tasks/bundled_works.rb doesn't know", error.message
  end

  def test_finds_a_notice_that_another_holder_put_into_a_source_file_of_a_package_after_its_notices_were_written
    own_header("ts-morph", "Copyright (c) 2017 David Sherret\n// Permission is hereby granted, free of charge, to any person obtaining a copy\n")
    NpmNotices.write(@root, sbom: locked)
    own_header("ts-morph", "Copyright (c) 2019 Julian Gruber\n// Permission is hereby granted, free of charge, to any person obtaining a copy\n")

    assert_equal ["#{PLUGIN}/node_modules/ts-morph/dist/own.js has a license notice of a work that tasks/bundled_works.rb doesn't know"], NpmNotices.problems(@root)
  end

  def test_finds_a_license_notice_that_came_into_the_app_after_its_notices_were_written
    NpmNotices.write(@root, sbom: locked)
    write(@root, "#{PLUGIN}/node_modules/ts-morph/dist/vendored.js", "// Permission is hereby granted\n")

    assert_equal ["#{PLUGIN}/node_modules/ts-morph/dist/vendored.js has a license notice of a work that tasks/bundled_works.rb doesn't know"], NpmNotices.problems(@root)
  end

  def test_finds_every_part_of_a_bundled_work_that_the_notices_and_the_sbom_lack
    bundle_typescript

    assert_equal [
      "THIRD-PARTY-NOTICES.txt lacks TypeScript 6.0.2 (Apache-2.0)",
      "THIRD-PARTY-NOTICES.txt lacks the license text of TypeScript 6.0.2 (Apache-2.0)",
      "THIRD-PARTY-SBOM.spdx.json lacks TypeScript 6.0.2 (Apache-2.0)",
      "THIRD-PARTY-SBOM.spdx.json lacks the relationships that say each package carrying TypeScript 6.0.2 (Apache-2.0) contains it",
], NpmNotices.problems(@root).grep(/TypeScript/)
  end

  def test_finds_no_bundled_work_missing_once_it_was_added
    bundle_typescript
    bundle_tslib

    NpmNotices.write(@root, sbom: locked, release: -> (*) { RELEASE })

    assert_empty NpmNotices.problems(@root)
  end

  def test_finds_the_entry_of_a_bundled_work_gone_from_the_notices
    bundle_tslib
    NpmNotices.write(@root, sbom: locked)
    notices = File.join(@root, "THIRD-PARTY-NOTICES.txt")
    File.binwrite(notices, File.binread(notices).sub("tslib (bundled work)", "tslib (a work)"))

    assert_equal ["THIRD-PARTY-NOTICES.txt lacks tslib (0BSD)"], NpmNotices.problems(@root)
  end

  def test_finds_the_license_text_of_a_bundled_work_gone_from_the_notices
    bundle_typescript
    NpmNotices.write(@root, sbom: locked, release: -> (*) { RELEASE })
    notices = File.join(@root, "THIRD-PARTY-NOTICES.txt")
    File.binwrite(notices, File.binread(notices).sub("=== typescript-6.0.2/LICENSE.txt", "=== typescript-6.0.2/README.txt"))

    assert_equal ["THIRD-PARTY-NOTICES.txt lacks the license text of TypeScript 6.0.2 (Apache-2.0)"], NpmNotices.problems(@root)
  end

  def test_finds_a_bundled_work_gone_from_the_sbom_or_no_longer_contained_by_the_package_that_carries_it
    bundle_tslib
    NpmNotices.write(@root, sbom: locked)
    sbom = File.join(@root, "THIRD-PARTY-SBOM.spdx.json")
    document = JSON.parse(File.binread(sbom))
    document["relationships"].reject! { |each| each["spdxElementId"] == "SPDXRef-Package-ts-morph-28.0.0" && each["relationshipType"] == "CONTAINS" }
    File.binwrite(sbom, JSON.generate(document))

    assert_equal ["THIRD-PARTY-SBOM.spdx.json lacks the relationships that say each package carrying tslib (0BSD) contains it"], NpmNotices.problems(@root)

    document["packages"].reject! { |package| package["name"] == "tslib" }
    File.binwrite(sbom, JSON.generate(document))

    assert_includes NpmNotices.problems(@root), "THIRD-PARTY-SBOM.spdx.json lacks tslib (0BSD)"
  end

  def test_asks_npm_for_the_sbom_of_a_lockfile_without_reaching_a_registry_or_the_packages_of_development
    folder = File.join(@root, "locked")
    write(folder, "package.json", JSON.generate("name" => "locked", "version" => "1.0.0", "license" => "MIT",
      "dependencies" => { "left-pad" => "1.3.0" }, "devDependencies" => { "dev-only" => "2.0.0" }))
    write(folder, "package-lock.json", JSON.generate("name" => "locked", "version" => "1.0.0", "lockfileVersion" => 3, "requires" => true, "packages" => {
      "" => { "name" => "locked", "version" => "1.0.0", "license" => "MIT", "dependencies" => { "left-pad" => "1.3.0" }, "devDependencies" => { "dev-only" => "2.0.0" } },
      "node_modules/left-pad" => { "version" => "1.3.0", "resolved" => "https://registry.npmjs.org/left-pad/-/left-pad-1.3.0.tgz", "integrity" => "sha512-#{'A' * 86}==", "license" => "WTFPL" },
      "node_modules/dev-only" => { "version" => "2.0.0", "resolved" => "https://registry.npmjs.org/dev-only/-/dev-only-2.0.0.tgz", "integrity" => "sha512-#{'B' * 86}==", "dev" => true, "license" => "ISC" },
    }))

    document = NpmNotices.npm_sbom(folder)

    assert_equal [["locked", "1.0.0", "MIT"], ["left-pad", "1.3.0", "WTFPL"]],
      document["packages"].map { |package| package.values_at("name", "versionInfo", "licenseDeclared") }
  end

  def test_says_what_npm_printed_when_it_cannot_make_the_sbom
    error = assert_raises(NpmNotices::Failure) { NpmNotices.npm_sbom(@root) }

    assert_match(/\Anpm sbom failed in #{Regexp.escape(@root)}:\n/, error.message)
  end

  private def locked = sbom_of("@ts-morph/common" => "0.29.1", "ts-morph" => "28.0.0")

  # A source file of the package +name+ (MIT, with David Sherret named in
  # its license file) that starts with a license notice, which has
  # +notice+ after its first comment line.
  private def own_header(name, notice)
    write(@root, "#{PLUGIN}/node_modules/#{name}/LICENSE", "The MIT License (MIT)\n\nCopyright (c) 2017 David Sherret\n")
    write(@root, "#{PLUGIN}/node_modules/#{name}/dist/own.js", "// #{notice}\nexport {};\n")
  end

  # TypeScript, as @ts-morph/common bundles it: Microsoft's notice at the
  # top of dist/typescript.js, and its version in the code.
  private def bundle_typescript(version = "6.0.2")
    write(@root, "#{PLUGIN}/node_modules/@ts-morph/common/dist/typescript.js", "#{APACHE_HEADER}var ts = {};\nvar version = \"#{version}\";\n")
  end

  # The helpers of tslib, as rollup left them in the two packages that bundle them.
  private def bundle_tslib
    %w[ts-morph/dist/ts-morph.js @ts-morph/common/dist/ts-morph-common.js].each do |file|
      write(@root, "#{PLUGIN}/node_modules/#{file}", "class A {}\n\n#{BSD_HEADER}function __esDecorate() {}\n")
    end
  end

  private def install(name, version, license: "MIT", manifest: { "license" => license }, at: "#{PLUGIN}/node_modules")
    folder = "#{at}/#{name}"
    write(@root, "#{folder}/package.json", JSON.generate({ "name" => name, "version" => version }.merge(manifest)))
    write(@root, "#{folder}/LICENSE", "The #{license} License\n")
  end

  # What npm sbom answers for a lockfile that locks +locked+, a name and a
  # version for each package, under the plugin's own package.
  private def sbom_of(locked)
    root = { "name" => "example-plugin", "SPDXID" => "SPDXRef-Package-example-plugin", "versionInfo" => "0.2.0", "packageFileName" => "" }
    packages = locked.map do |name, version|
      {
"name" => name,
"SPDXID" => "SPDXRef-Package-#{name.delete_prefix('@').tr('/', '.')}-#{version}",
"versionInfo" => version,
"packageFileName" => "node_modules/#{name}",
"downloadLocation" => "https://registry.npmjs.org/#{name}/-/#{name.split('/').last}-#{version}.tgz",
"licenseDeclared" => "MIT",
}
    end
    document = {
"creationInfo" => { "created" => "2026-11-22T09:13:41Z", "creators" => ["Tool: npm/cli-11.20.0"] },
"documentDescribes" => [root["SPDXID"]],
"packages" => [root, *packages],
"relationships" => [
  { "spdxElementId" => "SPDXRef-DOCUMENT", "relatedSpdxElement" => root["SPDXID"], "relationshipType" => "DESCRIBES" },
  *packages.map { |package| { "spdxElementId" => package["SPDXID"], "relatedSpdxElement" => root["SPDXID"], "relationshipType" => "DEPENDENCY_OF" } },
],
}
    -> (_folder) { document }
  end
end
