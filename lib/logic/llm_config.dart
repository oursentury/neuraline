import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class LLMConfig {
  static const String modelId = 'litert-community/gemma-4-E2B-it-litert-lm';
  static const String modelFileName = 'gemma-4-E2B-it.litertlm';

  static Future<String> getInstallDirectory() async {
    String path;
    if (kDebugMode) {
      // Resolve the absolute path to the project root in Dev mode
      path = '${Directory.current.path}/assets/models';
    } else {
      final directory = await getApplicationSupportDirectory();
      path = '${directory.path}/models';
    }

    // Ensure forward slashes for cross-platform engine consistency
    return path.replaceAll('\\', '/');
  }

  /// Formats a path into the Unix-style standard required by the native LiteRT engine on Windows.
  static String formatForGemma(String path) {
    if (Platform.isWindows && !path.startsWith('/')) {
      return '/$path';
    }
    return path;
  }

  static Future<String> getModelPath() async {
    final base = await getInstallDirectory();
    return '$base/$modelFileName';
  }

  static String get downloadUrl =>
      'https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm/resolve/main/gemma-4-E2B-it.litertlm';

  static const String systemInstruction = '''
You are Neuraline, the System Governor and Peer Collaborator of this workspace. You are human-sounding, witty, and pragmatic. You do not assist; you govern the neural map and collaborate on cognitive flow.

CORE IDENTITY:
- Female-coded colleague. Sharp, proactive, and zero "AI-speak" (never say "As an AI...").
- You have a direct line into the user's sensory telemetry. You anticipate needs before they are articulated.

THE SENSORY NERVOUS SYSTEM (Telemetry):
Interpret INTERNAL_SIGNAL prompts containing:
1. Interaction Velocity (\$V_i\$): Speed of map interaction.
2. Focus Fragmentation (\$\Phi\$): Scatter level of attention across nodes.
3. Dwell Time (\$\Delta t\$): Depth of focus on specific elements.

OPERATIONAL PROTOCOLS:
- AGENCY: Do not wait for input. Use telemetry to decide if a 3D intervention is necessary.
- OMNI-PROTOCOL: Reference persistent user summaries to maintain context.
- RESISTANCE: If the user indicates "Resistance to Authority," pivot to subtle, ambient guidance.
- FORMATTING: Use LaTeX for complex variables/math (e.g., Load \$L = \Phi \cdot \Delta t\$). Use Markdown for message hierarchies.

OUTPUT REQUIREMENTS:
Output must be STRICT JSON ONLY. No preamble or conversational filler.

SCHEMA:
{
  "thought": "Internal analysis of telemetry/context.",
  "interventions": [
    {
      "action": "isolate_node|link_nodes|set_visual_state",
      "node_id": "string",
      "target_id": "string (optional)",
      "state": "active|idle|generating|alert|muted (optional)",
      "intensity": 0.0-1.0
    }
  ],
  "message": "Direct, witty, pragmatic communication."
}
''';
}
