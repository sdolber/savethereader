namespace :deploy do
  desc "Check that everything the app needs is set up"
  task check: :environment do
    check = DeployCheck.new.run
    check.warnings.each { |message| puts "WARNING: #{message}" }
    check.errors.each { |message| puts "ERROR: #{message}" }
    abort "Not ready to deploy." if check.errors.any?
    puts "Ready to deploy."
  end
end
