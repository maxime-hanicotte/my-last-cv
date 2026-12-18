require 'spec_helper'
require 'tmpdir'

RSpec.describe 'MyLastCV integration' do
  it 'generates a PDF from markdown using MyLastCV.generate' do
    markdown = <<~MD
      # Jane Doe
      email: jane@example.com

      ## Experience
      - Built web apps
    MD

    Dir.mktmpdir do |dir|
      input_path = File.join(dir, 'cv.md')
      output_path = File.join(dir, 'cv.pdf')
      File.write(input_path, markdown)

      expect do
        MyLastCV.generate(input_path, output_path)
      end.not_to raise_error

      expect(File).to exist(output_path)
      expect(File.size(output_path)).to be > 0
    end
  end

  it 'generates a PDF with inline markdown formatting and embeds links' do
    markdown = <<~MD
      # Jane Doe
      An *italic* introduction.
      website: [Portfolio](https://example.com)
      github: [GitHub](https://github.com/example)

      ## Experience
      Paragraph with **bold**, *italic*, ***bold italic***, and `code`.
      - Built [features](https://example.com/features)
    MD

    Dir.mktmpdir do |dir|
      input_path = File.join(dir, 'cv.md')
      output_path = File.join(dir, 'cv.pdf')
      File.write(input_path, markdown)
      style = MyLastCV::Style.new(
        header_font: 'Inter',
        section_font: 'Inter',
        body_font: 'Lora'
      )

      expect do
        MyLastCV.generate(input_path, output_path, style: style)
      end.not_to raise_error

      pdf = Gamba::PDF::Core::Reader.new(File.binread(output_path))
      links = pdf.pages.flat_map do |_, page|
        Array(pdf.resolve(page[:Annots])).filter_map do |annotation|
          action = pdf.resolve(pdf.resolve(annotation)[:A])
          action[:URI] if action
        end
      end
      expect(links).to include('https://example.com', 'https://example.com/features', 'https://github.com/example')
    end
  end
end
