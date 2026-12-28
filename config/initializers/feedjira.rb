# Keeps the markup of Atom entries written as inline XHTML.
Rails.application.config.to_prepare do
  [ Feedjira::Parser::Atom, Feedjira::Parser::AtomFeedBurner ].each { |parser| parser.preprocess_xml = true }
end
