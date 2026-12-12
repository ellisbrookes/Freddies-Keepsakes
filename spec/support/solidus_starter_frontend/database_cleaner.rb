RSpec.configure do |config|
  config.use_transactional_fixtures = false
  config.before :suite do
    DatabaseCleaner.clean_with :truncation
  end

  # Around each spec check if it is a Javascript test and switch between using
  # database transactions or not where necessary. Tag a spec `truncation: true`
  # when its code needs data to be committed, such as a database backup.
  config.around(:each) do |example|
    metadata = RSpec.current_example.metadata
    DatabaseCleaner.strategy = metadata[:js] || metadata[:truncation] ? :truncation : :transaction
    DatabaseCleaner.cleaning { example.run }
  end
end
