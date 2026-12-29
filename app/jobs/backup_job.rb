class BackupJob < ApplicationJob
  def perform
    return logger.warn("No backup made: the storage bucket isn't set up") unless BackupBucket.configured?

    BackupBucket.new.write(BackupBucket.key(Date.current.day), Backup.create)
    logger.info "Backup made"
  end
end
