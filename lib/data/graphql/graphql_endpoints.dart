class GraphQLEndpoints {
  const GraphQLEndpoints._();

  // Production by default; a local backend can be used with
  // --dart-define=SAIMO_API=http://localhost:8080/query (and SAIMO_WS).
  static const http = String.fromEnvironment('SAIMO_API', defaultValue: 'https://api.saimo.app/query');
  static const websocket = String.fromEnvironment('SAIMO_WS', defaultValue: 'wss://api.saimo.app/query');
}
