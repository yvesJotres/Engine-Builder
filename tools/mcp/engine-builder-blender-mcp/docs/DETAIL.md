# Blender MCP

A configuration-only bundle that adds the local Blender MCP bridge as the DSH MCP server
`blender`. Tools appear under the `mcp__blender__` namespace.

Requirements:

- The `MCP for Blender` add-on is enabled in the Blender 5.3 window that has the R6 scene open.
- Its local socket server is connected on `localhost:9876` (3D Viewport > Sidebar > MCP for Blender
  > Connect to MCP server).
- The `mcp-for-blender` Python bridge is installed in the user's Python 3.12 environment.

This bundle only wires the bridge into DSH; it does not change the R6 geometry by itself.
