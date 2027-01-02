# frozen_string_literal: true

module Jekyll::Spaceship
  module Artwork
    # Dates as the site's language writes them (`lang` or `locale`:
    # en, zh, ja, ko, fr, de, es), else in English; `date_format` names its
    # own format (strftime), with month names in the site's language.
    module Locale
      DEFAULT = '%b %-d, %Y'
      FORMATS = {
        'en' => DEFAULT, 'zh' => '%Y年%-m月%-d日', 'ja' => '%Y年%-m月%-d日', 'ko' => '%Y년 %-m월 %-d일',
        'fr' => '%-d %B %Y', 'de' => '%-d. %B %Y', 'es' => '%-d de %B de %Y'
      }.freeze
      MONTHS = {
        'fr' => %w[janvier février mars avril mai juin juillet août septembre octobre novembre décembre],
        'de' => %w[Januar Februar März April Mai Juni Juli August September Oktober November Dezember],
        'es' => %w[enero febrero marzo abril mayo junio julio agosto septiembre octubre noviembre diciembre]
      }.freeze
      ABBR = {
        'fr' => %w[janv. févr. mars avr. mai juin juil. août sept. oct. nov. déc.],
        'de' => %w[Jan. Feb. März Apr. Mai Juni Juli Aug. Sep. Okt. Nov. Dez.],
        'es' => %w[ene. feb. mar. abr. may. jun. jul. ago. sept. oct. nov. dic.]
      }.freeze

      # 'zh' of 'zh-CN', 'zh_Hans'...; nil for a language without a table
      def self.language(config)
        lang = [config['lang'], config['locale']].find { |v| v.is_a?(String) && !v.strip.empty? }
        code = lang.to_s.strip.downcase[/\A[a-z]{2}/]
        FORMATS.key?(code) ? code : nil
      end

      # The date as text, or nil without a date
      def self.date(value, format, language)
        time = time(value)
        return if time.nil?

        format ||= FORMATS[language] || DEFAULT
        if MONTHS.key?(language)
          format = format.gsub('%B', MONTHS[language][time.month - 1]).gsub('%b', ABBR[language][time.month - 1])
        end
        time.strftime(format)
      end

      def self.time(value)
        case value
        when Time, DateTime then value.to_time
        when Date then Time.utc(value.year, value.month, value.day)
        when String then value.strip.empty? ? nil : Jekyll::Utils.parse_date(value)
        end
      rescue StandardError
        nil
      end
    end
  end
end
