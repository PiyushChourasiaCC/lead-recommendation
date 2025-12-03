import { LightningElement, api, wire, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { getRecord } from 'lightning/uiRecordApi';
import analyzeLead from '@salesforce/apex/LeadRecommendationController.analyzeLead';
import askFollowUpQuestion from '@salesforce/apex/LeadRecommendationController.askFollowUpQuestion';

export default class LeadRecommendationEngine extends LightningElement {
    @api recordId; // Lead record ID from the record page
    
    @track isLoading = false;
    @track isChatLoading = false;
    @track hasAnalysis = false;
    @track analysisResult = {};
    @track liftsList = [];
    @track chatHistory = [];
    @track followUpQuestion = '';
    @track currentResponseId = null;
    @track loadingMessage = 'Analyzing lead with AI...';

    // Wire to get basic lead info
    @wire(getRecord, { recordId: '$recordId', fields: ['Lead.Name'] })
    lead;

    /**
     * Computed property to check if there are lifts to display
     */
    get hasLifts() {
        return this.liftsList && this.liftsList.length > 0;
    }

    /**
     * Computed property to check if there is chat history
     */
    get hasChatHistory() {
        return this.chatHistory && this.chatHistory.length > 0;
    }

    /**
     * Computed property to disable Ask button
     */
    get isAskDisabled() {
        return this.isChatLoading || !this.followUpQuestion || this.followUpQuestion.trim() === '';
    }

    /**
     * Format recommendation text for display
     */
    get formattedRecommendation() {
        if (!this.analysisResult.recommendation) {
            return '';
        }
        // Convert plain text to HTML with line breaks and formatting
        return this.formatTextToHtml(this.analysisResult.recommendation);
    }

    /**
     * Handle Analyze Lead button click
     * Clears previous analysis before starting new one
     */
    handleAnalyzeLead() {
        if (!this.recordId) {
            this.showError('No Lead record found. Please use this component on a Lead record page.');
            return;
        }

        // Clear previous analysis first
        this.clearAnalysis();

        this.isLoading = true;
        this.loadingMessage = 'Analyzing lead with AI...';

        analyzeLead({ leadId: this.recordId })
            .then(result => {
                if (result.success) {
                    this.analysisResult = result;
                    this.currentResponseId = result.responseId;
                    this.hasAnalysis = true;
                    
                    // Process lifts
                    this.processLifts(result.lifts);
                    
                    // Show success toast
                    this.showSuccess('Lead analysis completed successfully!');
                } else {
                    this.showError(result.errorMessage || 'Analysis failed. Please try again.');
                }
            })
            .catch(error => {
                this.showError(this.extractErrorMessage(error));
            })
            .finally(() => {
                this.isLoading = false;
            });
    }

    /**
     * Process lifts data for display
     */
    processLifts(liftsData) {
        if (!liftsData) {
            this.liftsList = [];
            return;
        }

        const liftsArray = [];
        for (const [dimension, values] of Object.entries(liftsData)) {
            if (values) {
                const liftValue = values.lift || 0;
                const actualValue = values.value;
                
                liftsArray.push({
                    key: dimension,
                    dimension: this.formatDimensionName(dimension),
                    lift: liftValue,
                    liftFormatted: this.formatLift(liftValue),
                    liftClass: this.getLiftClass(liftValue),
                    value: this.formatValue(actualValue)
                });
            }
        }

        // Sort by absolute lift value (descending)
        liftsArray.sort((a, b) => Math.abs(b.lift) - Math.abs(a.lift));
        
        this.liftsList = liftsArray;
    }

    /**
     * Format dimension name for display
     */
    formatDimensionName(dimension) {
        return dimension
            .split('_')
            .map(word => word.charAt(0).toUpperCase() + word.slice(1))
            .join(' ');
    }

    /**
     * Format value for display
     */
    formatValue(value) {
        // Check for boolean values FIRST (before null/undefined check)
        // because false is falsy but should return "No"
        if (value === true || value === 'true' || value === 'True') {
            return 'Yes';
        }
        if (value === false || value === 'false' || value === 'False') {
            return 'No';
        }
        
        // Then check for null/undefined/N/A
        if (value === null || value === undefined || value === 'N/A') {
            return 'N/A';
        }
        
        return String(value);
    }

    /**
     * Format lift value for display
     */
    formatLift(lift) {
        const percentage = (lift * 100).toFixed(1);
        return `${percentage > 0 ? '+' : ''}${percentage}%`;
    }

    /**
     * Get CSS class based on lift value
     */
    getLiftClass(lift) {
        if (lift > 0.05) {
            return 'lift-value lift-positive';
        } else if (lift < -0.05) {
            return 'lift-value lift-negative';
        }
        return 'lift-value lift-neutral';
    }

    /**
     * Format percentage for display
     */
    formatPercentage(value) {
        return `${(value * 100).toFixed(1)}%`;
    }

    /**
     * Handle follow-up question input change
     */
    handleQuestionChange(event) {
        this.followUpQuestion = event.target.value;
    }

    /**
     * Handle Enter key press in question input
     */
    handleQuestionKeyUp(event) {
        if (event.key === 'Enter' && !this.isAskDisabled) {
            this.handleAskQuestion();
        }
    }

    /**
     * Handle Ask button click
     */
    handleAskQuestion() {
        if (!this.followUpQuestion || this.followUpQuestion.trim() === '') {
            return;
        }

        if (!this.currentResponseId) {
            this.showError('No active session. Please analyze the lead first.');
            return;
        }

        // Add user message to chat
        this.addMessageToChat('user', this.followUpQuestion);
        
        const question = this.followUpQuestion;
        this.followUpQuestion = '';
        this.isChatLoading = true;
        this.loadingMessage = 'Processing your question...';

        askFollowUpQuestion({ 
            responseId: this.currentResponseId, 
            question: question 
        })
            .then(result => {
                if (result.success) {
                    // Update response ID for conversation continuity
                    this.currentResponseId = result.responseId;
                    
                    // Add AI response to chat
                    this.addMessageToChat('ai', result.recommendation);
                } else {
                    this.showError(result.errorMessage || 'Failed to process question. Please try again.');
                    // Remove the user message if request failed
                    this.chatHistory.pop();
                }
            })
            .catch(error => {
                this.showError(this.extractErrorMessage(error));
                // Remove the user message if request failed
                this.chatHistory.pop();
            })
            .finally(() => {
                this.isChatLoading = false;
            });
    }

    /**
     * Add message to chat history
     */
    addMessageToChat(sender, text) {
        const message = {
            id: `msg-${Date.now()}-${Math.random()}`,
            sender: sender === 'user' ? 'You' : 'AI Assistant',
            text: text,
            formattedText: this.formatTextToHtml(text),
            isUser: sender === 'user',
            cssClass: sender === 'user' ? 'chat-message user-message' : 'chat-message ai-message',
            icon: sender === 'user' ? 'standard:avatar' : 'standard:bot'
        };
        
        this.chatHistory = [...this.chatHistory, message];
        
        // Scroll to bottom after message is added
        this.scrollChatToBottom();
    }

    /**
     * Scroll chat history to bottom
     */
    scrollChatToBottom() {
        // Use setTimeout to ensure DOM is updated before scrolling
        setTimeout(() => {
            const chatContainer = this.refs.chatHistoryContainer;
            if (chatContainer) {
                chatContainer.scrollTop = chatContainer.scrollHeight;
            }
        }, 100);
    }

    /**
     * Format plain text to HTML with line breaks and basic formatting
     */
    formatTextToHtml(text) {
        if (!text) return '';
        
        let formatted = text;
        
        // Remove markdown horizontal rules (---)
        formatted = formatted.replace(/^---+$/gm, '');
        
        // Remove markdown headers but keep the text
        // #### Header -> Header (with bold)
        formatted = formatted.replace(/^####\s+(.+)$/gm, '<strong>$1</strong>');
        // ### Header -> Header (with bold and larger)
        formatted = formatted.replace(/^###\s+(.+)$/gm, '<strong style="font-size: 1.1em;">$1</strong>');
        // ## Header -> Header (with bold and larger)
        formatted = formatted.replace(/^##\s+(.+)$/gm, '<strong style="font-size: 1.2em;">$1</strong>');
        // # Header -> Header (with bold and larger)
        formatted = formatted.replace(/^#\s+(.+)$/gm, '<strong style="font-size: 1.3em;">$1</strong>');
        
        // Replace [+] and [-] with colored visual indicators
        // [+] -> Green checkmark/plus sign
        formatted = formatted.replace(/\[\+\]/g, '<span style="color: #2e844a; font-weight: bold;">✓</span>');
        // [-] -> Red warning/minus sign
        formatted = formatted.replace(/\[-\]/g, '<span style="color: #c23934; font-weight: bold;">✗</span>');
        
        // Convert markdown-style bold **text** to <strong>
        formatted = formatted.replace(/\*\*(.*?)\*\*/g, '<strong>$1</strong>');
        
        // Convert markdown-style italic *text* to <em>
        formatted = formatted.replace(/\*([^*]+)\*/g, '<em>$1</em>');
        
        // Convert line breaks to <br> BEFORE processing lists
        formatted = formatted.replace(/\n/g, '<br/>');
        
        // Convert markdown-style lists (- item or * item) to consistent bullets
        // BUT skip lines that already have checkmarks (✓) or crosses (✗)
        formatted = formatted.replace(/(?:^|<br\/>)[-*]\s+(.+?)(?=<br\/>|$)/g, function(match, content) {
            // If content contains checkmark or cross symbols, don't add bullet
            if (content.includes('✓') || content.includes('✗')) {
                return '<br/>' + content;
            }
            // Otherwise, add bullet
            return '<br/>• ' + content;
        });
        
        // Convert numbered lists (1. item, 2. item, etc.) to bullets
        formatted = formatted.replace(/(?:^|<br\/>)\d+\.\s+(.+?)(?=<br\/>|$)/g, '<br/>• $1');
        
        // Clean up leading <br/> if text starts with a bullet
        formatted = formatted.replace(/^<br\/>/, '');
        
        // Clean up multiple consecutive line breaks (max 2)
        formatted = formatted.replace(/(<br\/>){3,}/g, '<br/><br/>');
        
        return formatted;
    }

    /**
     * Handle Clear Chat button click
     */
    handleClearChat() {
        this.chatHistory = [];
        this.followUpQuestion = '';
    }

    /**
     * Clear analysis data
     */
    clearAnalysis() {
        this.hasAnalysis = false;
        this.analysisResult = {};
        this.liftsList = [];
        this.chatHistory = [];
        this.followUpQuestion = '';
        this.currentResponseId = null;
    }

    /**
     * Extract error message from error object
     */
    extractErrorMessage(error) {
        if (error.body) {
            if (error.body.message) {
                return error.body.message;
            }
            if (error.body.pageErrors && error.body.pageErrors.length > 0) {
                return error.body.pageErrors[0].message;
            }
        }
        if (error.message) {
            return error.message;
        }
        return 'An unexpected error occurred. Please try again.';
    }

    /**
     * Show success toast
     */
    showSuccess(message) {
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Success',
                message: message,
                variant: 'success'
            })
        );
    }

    /**
     * Show error toast
     */
    showError(message) {
        this.dispatchEvent(
            new ShowToastEvent({
                title: 'Error',
                message: message,
                variant: 'error',
                mode: 'sticky'
            })
        );
    }
}

