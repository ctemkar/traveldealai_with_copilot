const { VertexAI } = require('@google-cloud/vertexai');
require('dotenv').config();

const vertexAI = new VertexAI({
  project: process.env.GOOGLE_PROJECT_ID,
  location: process.env.GOOGLE_LOCATION,
});

const generativeModel = vertexAI.getGenerativeModel({
  model: 'gemini-1.5-flash',
});

async function scoreDeal(flightData) {
  const prompt = `
    Analyze this flight offer and provide a deal score (0-100), a label (e.g., "Great Deal", "Average", "Expensive"), and a short explanation.
    Flight Data: ${JSON.stringify(flightData)}
    
    Return the result as JSON with keys: score, label, aiExplanation.
  `;

  try {
    const result = await generativeModel.generateContent(prompt);
    const response = result.response;
    const text = response.candidates[0].content.parts[0].text;
    
    // Basic JSON extraction from markdown if needed
    const jsonMatch = text.match(/\{.*\}/s);
    if (jsonMatch) {
      return JSON.parse(jsonMatch[0]);
    }
    return { score: 50, label: 'Unknown', aiExplanation: 'Could not analyze deal.' };
  } catch (error) {
    console.error('Gemini Scoring Error:', error);
    return { score: 50, label: 'Error', aiExplanation: 'Error analyzing deal.' };
  }
}

module.exports = { scoreDeal };
