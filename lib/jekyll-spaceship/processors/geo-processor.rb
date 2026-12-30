# frozen_string_literal: true

require 'cgi'
require 'json'
require 'set'

module Jekyll::Spaceship
  # Maps and 3D models, as on GitHub: fenced `geojson` and `topojson`
  # blocks become interactive Leaflet maps, `stl` (ASCII) blocks a three.js
  # viewer. The data stays in the page and the code block is kept as the
  # fallback when JavaScript or the libraries are not available. Opt-in:
  # add 'geo-processor' to the jekyll-spaceship processors list.
  class GeoProcessor < Processor
    def self.config
      {
        'leaflet' => {
          'css' => 'https://cdn.jsdelivr.net/npm/leaflet@1.9.4/dist/leaflet.css',
          'js' => 'https://cdn.jsdelivr.net/npm/leaflet@1.9.4/dist/leaflet.js'
        },
        'topojson' => 'https://cdn.jsdelivr.net/npm/topojson-client@3.1.0/dist/topojson-client.min.js',
        # base url of the three package: build/ and examples/jsm/ under it
        'three' => 'https://cdn.jsdelivr.net/npm/three@0.188.0/',
        'tiles' => 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
        'attribution' => '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors',
        'height' => '400px'
      }
    end

    MAP_TYPES = %w[geojson topojson].freeze
    LANGUAGES = (MAP_TYPES + %w[stl]).freeze
    CONTAINERS = '.geo-map, .stl-model, noscript'

    def html_may_apply?(html)
      LANGUAGES.any? { |lang| html.include?("language-#{lang}") }
    end

    def on_handle_html_document(doc)
      root = Html.body(doc) || doc
      found = Set.new
      LANGUAGES.each do |lang|
        root.css("div.language-#{lang}, pre > code.language-#{lang}").each do |node|
          next if node.ancestors.any? { |a| a.element? && a.matches?(CONTAINERS) }

          node = node.parent if node.name == 'code'
          found << lang if replace(doc, node, lang)
        end
      end
      return if found.empty?

      self.handled = true
      add_assets(doc, root, found)
    end

    # Feed readers run no script: a link to the entry instead
    def on_handle_feed(body, url)
      body.css('.geo-map, .stl-model').each do |node|
        Feed::Fallback.link(node, url, node.classes.include?('stl-model') ? 'View the 3D model' : 'View the map')
      end
    end

    private

    # A page rendered without a layout is a fragment, which can't create
    # elements itself; its owning document can
    def element(doc, *args)
      doc.document.create_element(*args)
    end

    def replace(doc, node, lang)
      value = lang == 'stl' ? stl(node.text) : json(node.text, lang)
      return false if value.nil?

      container = element(doc, 'div')
      if lang == 'stl'
        container['class'] = 'stl-model'
      else
        container['class'] = 'geo-map'
        container['data-type'] = lang
      end
      script = element(doc, 'script', safe_json(value))
      script['type'] = 'application/json'
      fallback = element(doc, 'noscript')
      node.replace(container)
      container.add_child(script)
      container.add_child(fallback)
      fallback.add_child(node)
      true
    end

    def json(text, lang)
      JSON.parse(text)
    rescue JSON::ParserError => e
      warn_invalid(lang, e.message.lines.first.to_s.strip)
      nil
    end

    def stl(text)
      text = text.strip
      return text if text.match?(/\Asolid\b/) && text.match?(/\bvertex\b/) && text.match?(/\bendsolid\b/)

      warn_invalid('stl', 'not an ASCII STL solid')
      nil
    end

    def warn_invalid(lang, reason)
      where = page.respond_to?(:relative_path) ? " in #{page.relative_path}" : ''
      logger.warn "invalid #{lang} block#{where} left as code: #{reason}"
    end

    # JSON for inside a <script>: no '<' can end it or open a comment
    def safe_json(value)
      JSON.generate(value).gsub('<', '\u003c')
    end

    def add_assets(doc, root, found)
      @assets_end = nil
      head = doc.at('head')
      return if (head || root).at('[data-spaceship="geo"]')

      style = element(doc, 'style', css)
      style['data-spaceship'] = 'geo'
      first_style = head&.at('link[rel~="stylesheet"], style')
      first_style ? first_style.add_previous_sibling(style) : append(head, root, style)

      maps = found.any? { |lang| MAP_TYPES.include?(lang) }
      add_map_assets(doc, head, root, found) if maps
      add_model_assets(doc, head, root) if found.include?('stl')
    end

    # assets go to the head, or before the content of pages without one
    def append(head, root, node)
      if head
        head.add_child(node)
      elsif (anchor = @assets_end)
        anchor.add_next_sibling(node)
      elsif root.children.first
        root.children.first.add_previous_sibling(node)
      else
        root.add_child(node)
      end
      @assets_end = node unless head
    end

    def add_map_assets(doc, head, root, found)
      leaflet = config['leaflet'] || {}
      link = element(doc, 'link', rel: 'stylesheet', href: leaflet['css'].to_s)
      append(head, root, link)
      append(head, root, element(doc, 'script', src: leaflet['js'].to_s))
      if found.include?('topojson')
        append(head, root, element(doc, 'script', src: config['topojson'].to_s))
      end
      init = element(doc, 'script', map_script)
      init['data-spaceship'] = 'geo-map'
      append(head, root, init)
    end

    def add_model_assets(doc, head, root)
      base = config['three'].to_s
      base += '/' unless base.end_with?('/')
      imports = {
        'imports' => {
          'three' => "#{base}build/three.module.js",
          'three/addons/' => "#{base}examples/jsm/"
        }
      }
      map = element(doc, 'script', safe_json(imports))
      map['type'] = 'importmap'
      # an import map must come before any module script
      first_script = head&.at('script')
      first_script ? first_script.add_previous_sibling(map) : append(head, root, map)
      init = element(doc, 'script', MODEL_SCRIPT)
      init['type'] = 'module'
      init['data-spaceship'] = 'stl-model'
      append(head, root, init)
    end

    def css
      height = config['height'].to_s.gsub(/[;{}<>]/, '')
      ".geo-map,.stl-model{position:relative;height:#{height};margin-bottom:1rem;" \
        'border:1px solid #d1d9e0;border-radius:6px;overflow:hidden}' \
        '.stl-model canvas{display:block}' \
        '.geo-map .leaflet-popup-content th{text-align:left;padding-right:.5em}'
    end

    def map_script
      settings = { 'tiles' => config['tiles'].to_s, 'attribution' => config['attribution'].to_s }
      MAP_SCRIPT.sub('__CONFIG__') { safe_json(settings) }
    end

    # shows the kept code block in place of a map or model that can't render
    FALLBACK = <<~JS.strip
      function fallback(el) {
        var source = el.querySelector('noscript');
        if (source) el.outerHTML = source.textContent;
      }
    JS

    MAP_SCRIPT = <<~JS
      (function () {
        var cfg = __CONFIG__;
        #{FALLBACK}
        function esc(value) {
          return String(value).replace(/[&<>"']/g, function (c) { return '&#' + c.charCodeAt(0) + ';'; });
        }
        function popup(feature, layer) {
          var props = feature.properties || {};
          var keys = Object.keys(props);
          if (!keys.length) return;
          layer.bindPopup('<table>' + keys.map(function (key) {
            var value = props[key];
            if (value !== null && typeof value === 'object') value = JSON.stringify(value);
            return '<tr><th>' + esc(key) + '</th><td>' + esc(value) + '</td></tr>';
          }).join('') + '</table>');
        }
        function layers(type, data) {
          if (type !== 'topojson') return [data];
          return Object.keys(data.objects || {}).map(function (key) {
            return topojson.feature(data, data.objects[key]);
          });
        }
        function render(el) {
          var type = el.getAttribute('data-type');
          if (typeof L === 'undefined' || (type === 'topojson' && typeof topojson === 'undefined')) {
            return fallback(el);
          }
          var data = JSON.parse(el.querySelector('script[type="application/json"]').textContent);
          var map = L.map(el);
          L.tileLayer(cfg.tiles, { attribution: cfg.attribution, maxZoom: 19 }).addTo(map);
          var group = L.featureGroup(layers(type, data).map(function (layer) {
            return L.geoJSON(layer, { onEachFeature: popup });
          })).addTo(map);
          var bounds = group.getBounds();
          if (bounds.isValid()) map.fitBounds(bounds, { padding: [20, 20], maxZoom: 15 });
          else map.setView([0, 0], 1);
        }
        function init() {
          Array.prototype.forEach.call(document.querySelectorAll('.geo-map'), function (el) {
            try { render(el); } catch (e) { console.error(e); fallback(el); }
          });
        }
        if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init);
        else init();
      })();
    JS

    MODEL_SCRIPT = <<~JS
      #{FALLBACK}
      function show(el, THREE, STLLoader, OrbitControls) {
        var text = JSON.parse(el.querySelector('script[type="application/json"]').textContent);
        var geometry = new STLLoader().parse(text);
        geometry.rotateX(-Math.PI / 2); // STL is Z-up
        geometry.center();
        geometry.computeBoundingSphere();
        var r = geometry.boundingSphere.radius || 1;
        var width = el.clientWidth || 400, height = el.clientHeight || 400;
        var scene = new THREE.Scene();
        scene.background = new THREE.Color(0xf6f8fa);
        scene.add(new THREE.HemisphereLight(0xffffff, 0x888888, 1.5));
        var camera = new THREE.PerspectiveCamera(45, width / height, r / 100, r * 100);
        camera.position.set(r * 1.6, r * 1.2, r * 2.2);
        var light = new THREE.DirectionalLight(0xffffff, 2);
        light.position.set(1, 1, 1);
        camera.add(light);
        scene.add(camera);
        var material = new THREE.MeshStandardMaterial({ color: 0x0969da, side: THREE.DoubleSide });
        scene.add(new THREE.Mesh(geometry, material));
        var renderer = new THREE.WebGLRenderer({ antialias: true });
        renderer.setPixelRatio(window.devicePixelRatio);
        renderer.setSize(width, height);
        el.appendChild(renderer.domElement);
        var draw = function () { renderer.render(scene, camera); };
        new OrbitControls(camera, renderer.domElement).addEventListener('change', draw);
        new ResizeObserver(function () {
          var w = el.clientWidth, h = el.clientHeight;
          if (!w || !h) return;
          camera.aspect = w / h;
          camera.updateProjectionMatrix();
          renderer.setSize(w, h);
          draw();
        }).observe(el);
        draw();
      }
      var models = document.querySelectorAll('.stl-model');
      Promise.all([
        import('three'),
        import('three/addons/loaders/STLLoader.js'),
        import('three/addons/controls/OrbitControls.js')
      ]).then(function (mods) {
        models.forEach(function (el) {
          try { show(el, mods[0], mods[1].STLLoader, mods[2].OrbitControls); }
          catch (e) { console.error(e); fallback(el); }
        });
      }, function (e) { console.error(e); models.forEach(fallback); });
    JS
  end
end
