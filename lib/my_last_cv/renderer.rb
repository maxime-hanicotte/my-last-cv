require 'gamba/prawn'
require 'fileutils'
require_relative 'icons'
require_relative 'inline'

module MyLastCV
  class Renderer
    def initialize(parsed_cv, style: Style.new)
      @parsed_cv = parsed_cv
      @style = style
    end

    def to_pdf(output_path)
      FileUtils.mkdir_p(File.dirname(output_path))
      Prawn::Document.generate(output_path, **@style.page_options) do |pdf|
        register_fonts(pdf)
        render_header(pdf)
        render_sections(pdf)
      end
    end

    private

    def resolved_fonts_dir
      candidates = []
      candidates << @style.fonts_dir if @style.fonts_dir
      candidates << ENV["MY_LAST_CV_FONTS_DIR"] if ENV["MY_LAST_CV_FONTS_DIR"]
      candidates << File.join(Dir.pwd, "fonts")

      # fallback if no fonts_dir specified
      candidates << File.expand_path("../../fonts", __dir__)

      candidates.find { |p| p && Dir.exist?(p) }
    end

    def register_fonts(pdf)
      bundled_fonts = File.expand_path("../../fonts", __dir__)
      pdf.font_families.update(
        "fas" => { normal: File.join(bundled_fonts, "fa-solid.ttf") },
        "fab" => { normal: File.join(bundled_fonts, "fa-brands.ttf") }
      )

      fonts_dir = resolved_fonts_dir
      return unless fonts_dir

      pdf.font_families.update(
        "Inter" => font_family_files(fonts_dir, "Inter"),
        "Lora" => font_family_files(fonts_dir, "Lora")
      )
    end

    def font_family_files(fonts_dir, family)
      regular = File.join(fonts_dir, "#{family}-Regular.ttf")
      bold = File.join(fonts_dir, "#{family}-Bold.ttf")
      italic = File.join(fonts_dir, "#{family}-Italic.ttf")
      bold_italic = File.join(fonts_dir, "#{family}-BoldItalic.ttf")

      {
        normal: regular,
        bold: bold,
        italic: File.file?(italic) ? italic : regular,
        bold_italic: File.file?(bold_italic) ? bold_italic : bold
      }
    end

    def render_header(pdf)
      pdf.move_down 4
      pdf.font(@style.body_font)
      contact = @parsed_cv[:contact] || {}
      contact.each do |key, value|
        next if redundant_contact_field?(key, value)

        family, glyph = MyLastCV::Icons::MAP.fetch(key.to_sym)
        icon = "<font name=\"#{family}\">#{glyph}</font>"
        pdf.text("#{icon}  #{Inline.parse(value)}", size: @style.body_size, inline_format: true)
      end

      pdf.move_down 2
      pdf.font(@style.header_font)
      with_color(pdf, @style.accent_color) do
        pdf.text(@parsed_cv[:title] || '-', size: @style.header_size, align: :center)
      end

      pdf.move_down 4
      pdf.stroke_color(@style.accent_color)
      pdf.stroke_horizontal_rule

      if @parsed_cv[:intro]&.any?
        pdf.move_down 4
        @parsed_cv[:intro].each do |p|
          pdf.text(Inline.parse(p), size: @style.body_size, leading: 2, inline_format: true)
        end
      end
      pdf.move_down 4
    end

    def redundant_contact_field?(key, value)
      case key
      when "name"
        value.to_s.strip.casecmp?(@parsed_cv[:title].to_s.strip)
      when "title"
        title = value.to_s.strip
        Array(@parsed_cv[:intro]).any? do |paragraph|
          paragraph.to_s.sub(/\A\*+/, "").start_with?(title)
        end
      else
        false
      end
    end

    def render_sections(pdf)
      (@parsed_cv[:sections] || []).each do |section|
        pdf.move_down 4
        pdf.font(@style.section_font)

        with_color(pdf, @style.accent_color) do
          pdf.text(Inline.parse(section[:title]), size: @style.section_size, style: :bold, inline_format: true)
        end

        render_items(pdf, section[:items])

        (section[:elements] || []).each do |el|
          pdf.move_down 3
          pdf.font(@style.section_font)
          pdf.text(Inline.parse(el[:title]), size: (@style.section_size - 3), style: :bold, inline_format: true)
          render_items(pdf, el[:items])
        end
      end
    end

    def render_items(pdf, items)
      return if items.nil? || items.empty?

      pdf.move_down 1
      pdf.font(@style.body_font)

      (items || []).each do |item|
        case item[:type]
        when :bullet
          pdf.text("• #{Inline.parse(item[:text])}", size: @style.body_size, indent_paragraphs: 16, inline_format: true)
        when :paragraph
          pdf.text(Inline.parse(item[:text]), size: @style.body_size, leading: 2, inline_format: true)
          pdf.move_down 1
        else
          # fallback (au cas où)
          pdf.text(item.to_s, size: @style.body_size)
        end
      end
    end

    def with_color(pdf, hex)
      return yield if hex.to_s.strip.empty?
      previous = pdf.fill_color
      pdf.fill_color(hex)
      yield
    ensure
      pdf.fill_color(previous) if previous
    end
  end
end
