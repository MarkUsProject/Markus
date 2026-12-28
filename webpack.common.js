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
    fonts: "./app/assets/stylesheets/entrypoints/fonts.scss",
    katex: "./app/assets/stylesheets/entrypoints/katex.scss",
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
          {
            loader: "css-loader",
            options: {
              // Load one loader (postcss-loader) after css-loader.
              // This ensures imported library CSS gets autoprefixer without Sass reprocessing it.
              importLoaders: 1,
            },
          },
          {loader: "postcss-loader"},
          {
            loader: "sass-loader",
            options: {
              sassOptions: {
                // Never emit a byte-order mark (or @charset). In compressed (production) output, Sass starts files
                // with non-ASCII characters with a byte-order mark, and css-loader places plain CSS imports before
                // the Sass output, so the mark lands mid-file and invalidates the rule that follows it.
                charset: false,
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
    // Each dynamic import() becomes a separate chunk, loaded when the import runs. Propshaft only
    // serves digest-stamped paths, and serves files named "-<hash>.digested" under their own name,
    // which is the name webpack's runtime requests.
    chunkFilename: "[name]-[contenthash].digested.js",
    // Load chunks from the folder application_webpack.js was loaded from, so that chunk URLs follow
    // the relative URL root and assets prefix without either being built in.
    publicPath: "auto",
  },
  plugins: [
    new MiniCssExtractPlugin({chunkFilename: "[name]-[contenthash].digested.css"}),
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
