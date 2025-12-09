"""
Lambda Function para Container com Selenium
Python 3.14
"""

import os
import json
import logging
from selenium import webdriver
from selenium.webdriver.chrome.options import Options
from selenium.webdriver.chrome.service import Service

logger = logging.getLogger()
logger.setLevel(logging.INFO)


def lambda_handler(event, context):
    logger.info("=== Iniciando Lambda (Container) ===")
    
    url = event.get('url', 'https://example.com')
    action = event.get('action', 'get_title')
    
    # Configurar Chrome Options
    chrome_options = Options()
    chrome_options.binary_location = '/opt/chrome/chrome'
    
    # Opções essenciais para Lambda
    chrome_options.add_argument('--headless=new')
    chrome_options.add_argument('--no-sandbox')
    chrome_options.add_argument('--disable-dev-shm-usage')
    chrome_options.add_argument('--disable-gpu')
    chrome_options.add_argument('--disable-dev-tools')
    chrome_options.add_argument('--no-zygote')
    chrome_options.add_argument('--single-process')
    
    # Opções adicionais para estabilidade
    chrome_options.add_argument('--disable-software-rasterizer')
    chrome_options.add_argument('--disable-extensions')
    chrome_options.add_argument('--disable-background-networking')
    chrome_options.add_argument('--disable-default-apps')
    chrome_options.add_argument('--disable-sync')
    chrome_options.add_argument('--no-first-run')
    
    # Diretórios temporários
    chrome_options.add_argument('--user-data-dir=/tmp/user-data')
    chrome_options.add_argument('--data-path=/tmp/data-path')
    chrome_options.add_argument('--homedir=/tmp')
    chrome_options.add_argument('--disk-cache-dir=/tmp/cache-dir')
    chrome_options.add_argument('--window-size=1920,1080')
    
    # Configurar variáveis de ambiente
    os.environ['HOME'] = '/tmp'
    os.environ['TMPDIR'] = '/tmp'
    
    service = Service(
        executable_path='/opt/chromedriver',
        log_output='/tmp/chromedriver.log'
    )
    
    driver = None
    
    try:
        logger.info("Iniciando Chrome WebDriver...")
        driver = webdriver.Chrome(service=service, options=chrome_options)
        
        logger.info(f"Navegando para: {url}")
        driver.get(url)
        
        result = {}
        
        if action == 'get_title':
            result['title'] = driver.title
            logger.info(f"Título: {driver.title}")
        elif action == 'get_text':
            from selenium.webdriver.common.by import By
            result['text'] = driver.find_element(By.TAG_NAME, 'body').text[:500]  # Primeiros 500 chars
            logger.info("Texto obtido")
        elif action == 'get_url':
            result['current_url'] = driver.current_url
            logger.info(f"URL: {driver.current_url}")
        elif action == 'screenshot':
            screenshot_path = '/tmp/screenshot.png'
            driver.save_screenshot(screenshot_path)
            import base64
            with open(screenshot_path, 'rb') as f:
                result['screenshot'] = base64.b64encode(f.read()).decode('utf-8')
            logger.info("Screenshot capturado")
        else:
            result['error'] = f'Ação desconhecida: {action}'
        
        return {
            'statusCode': 200,
            'body': json.dumps({
                'success': True,
                'result': result
            })
        }
    
    except Exception as e:
        logger.error(f"Erro: {str(e)}", exc_info=True)
        
        # Tentar ler log do chromedriver
        chromedriver_log = None
        try:
            with open('/tmp/chromedriver.log', 'r') as f:
                chromedriver_log = f.read()[-1000:]  # Últimas 1000 chars
                logger.error(f"ChromeDriver log: {chromedriver_log}")
        except:
            pass
        
        return {
            'statusCode': 500,
            'body': json.dumps({
                'success': False,
                'error': str(e),
                'chromedriver_log': chromedriver_log
            })
        }
    
    finally:
        if driver:
            try:
                driver.quit()
                logger.info("Driver fechado")
            except:
                pass
