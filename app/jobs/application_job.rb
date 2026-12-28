class ApplicationJob < ActiveJob::Base
  # The record was deleted while the job was waiting.
  discard_on ActiveJob::DeserializationError
end
