import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../models/pokemon.dart';
import 'widgets/correct_content.dart';
import 'widgets/playing_content.dart';
import 'widgets/quiz_top_bar.dart';
import 'widgets/score_board.dart';
import 'widgets/wrong_content.dart';

enum GameStatus { loading, playing, correct, wrong, error }

class PokemonQuizScreen extends StatefulWidget {
  const PokemonQuizScreen({super.key});

  @override
  State<PokemonQuizScreen> createState() => _PokemonQuizScreenState();
}

class _PokemonQuizScreenState extends State<PokemonQuizScreen> {
  final TextEditingController answerController = TextEditingController();
  final Random random = Random();
  final http.Client client = http.Client();

  Pokemon? pokemon;

  GameStatus status = GameStatus.loading;

  int score = 0;
  int hits = 0;
  int errors = 0;

  String userAnswer = '';
  String? hint;

  @override
  void initState() {
    super.initState();
    loadPokemon();
  }

  @override
  void dispose() {
    answerController.dispose();
    client.close();
    super.dispose();
  }

  Future<Pokemon> getPokemon(int id) async {
    final uri = Uri.parse('https://pokeapi.co/api/v2/pokemon/$id');

    final response = await client.get(uri);

    if (response.statusCode != 200) {
      throw Exception(
        'Erro ao buscar Pokémon. Código HTTP: ${response.statusCode}',
      );
    }

    final Map<String, dynamic> data =
        jsonDecode(response.body) as Map<String, dynamic>;

    return Pokemon.fromJson(data);
  }

  Future<void> loadPokemon() async {
    if (mounted) {
      setState(() {
        status = GameStatus.loading;
        pokemon = null;
        hint = null;
        userAnswer = '';
        answerController.clear();
      });
    }

    try {
      final int id = random.nextInt(151) + 1;

      final Pokemon result = await getPokemon(id);

      if (!mounted) {
        return;
      }

      setState(() {
        pokemon = result;
        status = GameStatus.playing;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        status = GameStatus.error;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível carregar o Pokémon.')),
      );
    }
  }

  void checkAnswer() {
    final Pokemon? currentPokemon = pokemon;

    if (currentPokemon == null || status != GameStatus.playing) {
      return;
    }

    final String answer = answerController.text.trim();

    if (answer.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Digite o nome do Pokémon.')),
      );

      return;
    }

    final String normalizedAnswer = normalize(answer);

    final String normalizedPokemon = normalize(currentPokemon.name);

    setState(() {
      userAnswer = answer;

      if (normalizedAnswer == normalizedPokemon) {
        status = GameStatus.correct;

        hits++;
        score += 10;
      } else {
        status = GameStatus.wrong;

        errors++;

        score = max(0, score - 5);
      }
    });
  }

  void showHint() {
    final Pokemon? currentPokemon = pokemon;

    if (currentPokemon == null || status != GameStatus.playing) {
      return;
    }

    if (currentPokemon.name.isEmpty) {
      return;
    }

    final String firstLetter = currentPokemon.name[0].toUpperCase();

    final String types = currentPokemon.types.map(formatName).join(' / ');

    setState(() {
      hint = 'Começa com "$firstLetter" e possui o tipo $types.';
    });
  }

  String normalize(String value) {
    return value
        .trim()
        .toLowerCase()
        .replaceAll('♀', '-f')
        .replaceAll('♂', '-m')
        .replaceAll(' ', '-');
  }

  String formatName(String name) {
    if (name.isEmpty) {
      return name;
    }

    return '${name[0].toUpperCase()}${name.substring(1)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            QuizTopBar(
              onSkip: status == GameStatus.loading ? null : loadPokemon,
            ),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    ScoreBoard(score: score, hits: hits, errors: errors),

                    const SizedBox(height: 16),

                    _buildGameCard(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGameCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: _buildContent(),
      ),
    );
  }

  Widget _buildContent() {
    switch (status) {
      case GameStatus.loading:
        return const SizedBox(
          key: ValueKey('loading'),
          height: 480,
          child: Center(child: CircularProgressIndicator()),
        );

      case GameStatus.playing:
        final Pokemon? currentPokemon = pokemon;

        if (currentPokemon == null) {
          return _buildErrorContent();
        }

        return PlayingContent(
          pokemon: currentPokemon,
          controller: answerController,
          hint: hint,
          onConfirm: checkAnswer,
          onHint: showHint,
        );

      case GameStatus.correct:
        final Pokemon? currentPokemon = pokemon;

        if (currentPokemon == null) {
          return _buildErrorContent();
        }

        return CorrectContent(pokemon: currentPokemon, onNext: loadPokemon);

      case GameStatus.wrong:
        final Pokemon? currentPokemon = pokemon;

        if (currentPokemon == null) {
          return _buildErrorContent();
        }

        return WrongContent(
          pokemon: currentPokemon,
          userAnswer: userAnswer,
          onNext: loadPokemon,
        );

      case GameStatus.error:
        return _buildErrorContent();
    }
  }

  Widget _buildErrorContent() {
    return SizedBox(
      key: const ValueKey('error'),
      height: 480,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 64),

            const SizedBox(height: 16),

            const Text(
              'Não foi possível carregar o Pokémon.',
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 16),

            FilledButton.icon(
              onPressed: loadPokemon,
              icon: const Icon(Icons.refresh),
              label: const Text('Tentar novamente'),
            ),
          ],
        ),
      ),
    );
  }
}