/// MCP 服务是否应随 Web 服务启动（可单测的纯函数）
library;

bool shouldStartMcpServer({
  required bool mcpEnabled,
  required bool webServiceRunning,
}) {
  return mcpEnabled && webServiceRunning;
}
