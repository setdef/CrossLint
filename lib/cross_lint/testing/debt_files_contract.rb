# frozen_string_literal: true

require_relative "debt_files_contract/read"
require_relative "debt_files_contract/write"
require_relative "debt_files_contract/move"

module CrossLint
  module Testing
    module DebtFilesContract
      include Read
      include Write
      include Move
    end
  end
end
