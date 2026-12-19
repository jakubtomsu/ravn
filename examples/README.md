# RAVN Examples

The examples show how to use individual packages and also how to combine them.
It also serves as a testbed for the entire project.

Exampels can be run as:
```
odin run examples\triangle
```

## Running in browser

Web builds require precompiled shaders. Once that is done, exporting is as simple as running the `web_export` tool:
```
odin run shaderc -- examples\triangle
odin run web_export -- examples\triangle
```

Then you can run a HTTP server to see the app running in the browser.