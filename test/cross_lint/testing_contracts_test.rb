# frozen_string_literal: true

require "test_helper"

# A contract is a module that each test class of an adapter includes, along
# with the modules it includes. Ruby lets the nearest module or the class
# replace a method of the same name from another, so a name defined in two
# places of one test class would silently drop one of them, a test among
# them.
class TestingContractsTest < Minitest::Test
  CONTRACTS = CrossLint::Testing.constants.map { |name| CrossLint::Testing.const_get(name) }
    .select { |each| each.instance_of?(Module) && each.name.end_with?("Contract") }

  # Each name that two of `places` define, with the places that define it.
  def self.collisions(places)
    defined = places.flat_map do |place|
      (place.instance_methods(false) + place.private_instance_methods(false)).map { |name| [name, place] }
    end
    defined.group_by(&:first).transform_values { |pairs| pairs.map(&:last) }.select { |_name, found| found.size > 1 }
  end

  # The modules of a contract in `ancestors`, and the class itself first.
  def self.places(klass)
    [klass, *klass.ancestors.select { |each| each.name.to_s.start_with?("CrossLint::Testing::") }].uniq
  end

  def test_there_are_contracts_to_check
    refute_empty CONTRACTS
  end

  def test_no_contract_defines_a_name_in_two_of_its_modules
    CONTRACTS.each do |contract|
      assert_empty self.class.collisions(self.class.places(contract)), contract.name
    end
  end

  def test_no_test_class_defines_a_name_a_contract_it_includes_defines
    classes = Minitest::Runnable.runnables.select { |each| each.is_a?(Class) && CONTRACTS.any? { |contract| each < contract } }

    refute_empty classes
    classes.each do |klass|
      assert_empty self.class.collisions(self.class.places(klass)), klass.name
    end
  end

  def test_finds_a_name_that_two_modules_of_a_contract_define
    first = Module.new { def shared = 1 }
    second = Module.new { private def shared = 2 }

    assert_equal [:shared], self.class.collisions([first, second]).keys
  end

  def test_finds_a_name_that_a_test_class_and_a_contract_define
    contract = Module.new { def test_reads = 1 }
    klass = Class.new(Minitest::Test) { include contract }
    klass.define_method(:test_reads) { 2 }

    assert_equal({ test_reads: [klass, contract] }, self.class.collisions([klass, contract]))
  end

  def test_finds_nothing_in_modules_that_define_different_names
    first = Module.new { def one = 1 }
    second = Module.new { def two = 2 }

    assert_empty self.class.collisions([first, second])
  end
end
