const path = require("path");
const webpack = require("webpack");
const MiniCssExtractPlugin = require("mini-css-extract-plugin");
const CopyWebpackPlugin = require("copy-webpack-plugin");

module.exports = {
  entry: {
    application_webpack: "./app/javascript/application_webpack.js",
    dark_theme: "./app/javascript/dark_theme.js",
    light_theme: "./app/javascript/light_theme.js",
    "pdf.worker": "pdfjs-dist/build/pdf.worker.mjs",
    application: "./app/assets/stylesheets/entrypoints/application.scss",
    notebook_common: "./app/assets/stylesheets/entrypoints/notebook_common.scss",
    notebook_dark: "./app/assets/stylesheets/entrypoints/notebook_dark.scss",
    notebook_light: "./app/assets/stylesheets/entrypoints/notebook_light.scss",
    rmd: "./app/assets/stylesheets/entrypoints/rmd.scss",
    rmd_dark: "./app/assets/stylesheets/entrypoints/rmd_dark.scss",
  },
  module: {
    rules: [
      {
        test: /\.(js|jsx)$/i,
        exclude: /node_modules/,
        use: ["babel-loader"],
      },
      {
        test: /\.(sass|scss|css)$/i,
        use: [
          MiniCssExtractPlugin.loader,
          // css-loader resolves url() references in CSS (relative to the entry file first, then
          // through resolve.modules below), and the asset rule inlines them as data URIs, so
          // Propshaft has nothing to rewrite and the CSS does not depend on the relative URL root
          // at build time. The Open Sans fonts are too large to inline, so their @font-face rules
          // are in app/views/layouts/_fonts.html.erb instead.
          "css-loader",
          {loader: "postcss-loader"},
          {
            loader: "sass-loader",
            options: {
              sassOptions: {
                // Mirror the --load-path flags previously used by the standalone sass watcher,
                // so @use paths in SCSS entrypoints resolve the same way.
                loadPaths: [
                  path.resolve(__dirname, "node_modules"),
                  path.resolve(__dirname, "app/assets/stylesheets"),
                  path.resolve(__dirname, "vendor/assets/stylesheets"),
                ],
              },
            },
          },
        ],
      },
      {
        test: /\.(png|jpe?g|gif|eot|woff2|woff|ttf|svg|ico)$/i,
        type: "asset/inline",
      },
    ],
  },
  output: {
    path: path.resolve(__dirname, "app/assets/builds"),
  },
  plugins: [
    new webpack.optimize.LimitChunkCountPlugin({
      maxChunks: 1,
    }),
    new MiniCssExtractPlugin(),
    new CopyWebpackPlugin({
      patterns: [
        // pdf.js >= 6 ships its image decoders (JBIG2, JPEG 2000) and colour management
        // as separate wasm modules that it fetches at runtime, appending the file name
        // itself to the `wasmUrl` passed to getDocument(). Propshaft only serves
        // digest-stamped paths, so these go to public/ (served as-is under the relative
        // URL root) instead of app/assets/builds. See Components/Result/pdf_viewer.jsx.
        {from: "node_modules/pdfjs-dist/wasm", to: path.resolve(__dirname, "public/wasm")},
      ],
    }),
    new webpack.ProvidePlugin({
      $: "jquery",
      jQuery: "jquery",
      "window.jQuery": "jquery",
    }),
  ],
  resolve: {
    extensions: [".js", ".json", ".jsx"],
    fallback: {util: false},
    modules: [
      path.resolve(__dirname, "app/assets"),
      path.resolve(__dirname, "vendor/assets"),
      path.resolve(__dirname, "public/javascripts"),
      "node_modules",
    ],
  },
};
